-- CM-4.2: position-policy authorization without operational club_admin dependency.

create or replace function public.can_manage_club_positions()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.has_active_platform_role('super_admin')
    or public.has_effective_permission('committee.manage_positions', 'global', null)
$$;

revoke all on function public.can_manage_club_positions() from anon, public;
grant execute on function public.can_manage_club_positions() to authenticated;

-- Historical club_admin grants remain queryable, but no longer produce permissions.
update public.platform_role_permission_policies
set is_active = false,
    updated_at = now()
where platform_role = 'club_admin'
  and is_active = true;

create or replace function public.prevent_new_club_admin_assignment()
returns trigger
language plpgsql
set search_path = public, auth, pg_temp
as $$
begin
  if new.role = 'club_admin'
    and new.status = 'active'
    and (
      tg_op = 'INSERT'
      or old.role is distinct from 'club_admin'
      or old.status is distinct from 'active'
    ) then
    raise exception 'club_admin is retired; use club positions and department memberships'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_new_club_admin_assignment_trigger on public.volunteer_platform_roles;
create trigger prevent_new_club_admin_assignment_trigger
before insert or update of role, status on public.volunteer_platform_roles
for each row execute function public.prevent_new_club_admin_assignment();

alter table public.staff_invitations
  drop constraint if exists staff_invitations_no_new_club_admin_check;
alter table public.staff_invitations
  add constraint staff_invitations_no_new_club_admin_check
  check (intended_platform_role is distinct from 'club_admin') not valid;

create or replace function public.assign_platform_role(
  p_profile_id uuid,
  p_role text,
  p_reason text
)
returns table(profile_id uuid, role text, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
begin
  if v_actor is null or not public.can_manage_platform_roles() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if p_role = 'club_admin' then
    raise exception 'club_admin is retired; assign an official position or department membership'
      using errcode = '42501';
  end if;

  if p_role not in ('super_admin', 'membership_admin', 'content_admin', 'department_admin') then
    raise exception 'Invalid platform role' using errcode = '22023';
  end if;

  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'Reason is required' using errcode = '22023';
  end if;

  if p_profile_id = v_actor then
    raise exception 'Self-escalation is not allowed' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.volunteer_profiles
    where id = p_profile_id
      and account_status = 'approved'
      and onboarding_status = 'approved'
      and archived_at is null
  ) then
    raise exception 'Target profile must be approved' using errcode = '22023';
  end if;

  if exists (
    select 1
    from public.volunteer_platform_roles
    where volunteer_profile_id = p_profile_id
      and role = p_role
      and status = 'active'
  ) then
    raise exception 'Role is already active' using errcode = '23505';
  end if;

  insert into public.volunteer_platform_roles (volunteer_profile_id, role, status, assigned_by)
  values (p_profile_id, p_role, 'active', v_actor);

  perform public.write_club_audit_log(
    'platform_role.assign',
    'volunteer_profile',
    p_profile_id,
    null,
    jsonb_build_object('role', p_role)
  );

  return query select p_profile_id, p_role, 'active'::text;
end;
$$;

create or replace function public.is_current_operational_president()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.volunteer_profiles profile
    join public.volunteer_club_positions assignment
      on assignment.volunteer_profile_id = profile.id
     and assignment.status = 'active'
    join public.club_positions position
      on position.id = assignment.club_position_id
     and position.slug = 'president'
     and position.status = 'active'
     and position.archived_at is null
    where profile.id = public.current_volunteer_profile_id()
      and profile.account_status = 'approved'
      and profile.onboarding_status = 'approved'
      and profile.archived_at is null
  )
$$;

create or replace function public.assign_club_position(
  p_profile_id uuid,
  p_position_id uuid,
  p_is_primary boolean default true,
  p_term_start date default current_date,
  p_reason text default null
)
returns table(assignment_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.volunteer_club_positions%rowtype;
  v_new_position public.club_positions%rowtype;
  v_closed_count integer := 0;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_actor is null or not public.can_manage_club_positions() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if p_profile_id = v_actor then
    raise exception 'Self position assignment is not allowed' using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.volunteer_profiles
    where id = p_profile_id
      and account_status = 'approved'
      and onboarding_status = 'approved'
      and archived_at is null
  ) then
    raise exception 'Target profile must be approved' using errcode = '22023';
  end if;

  select * into v_new_position
  from public.club_positions
  where id = p_position_id
    and status = 'active'
    and archived_at is null
  for update;

  if not found then
    raise exception 'Position must be active' using errcode = '22023';
  end if;

  if v_new_position.is_core_panel then
    update public.volunteer_club_positions assignment
    set status = 'ended',
        is_primary = false,
        term_end = coalesce(p_term_start, current_date),
        ended_by = v_actor,
        ended_at = now(),
        reason = coalesce(v_reason, 'Ended automatically before assigning a new core position')
    from public.club_positions position
    where position.id = assignment.club_position_id
      and position.is_core_panel = true
      and assignment.volunteer_profile_id = p_profile_id
      and assignment.status = 'active'
      and assignment.club_position_id <> p_position_id;

    get diagnostics v_closed_count = row_count;
  end if;

  insert into public.volunteer_club_positions (
    volunteer_profile_id, club_position_id, status, is_primary,
    term_start, assigned_by, reason
  )
  values (
    p_profile_id, p_position_id, 'active', coalesce(p_is_primary, true),
    coalesce(p_term_start, current_date), v_actor, v_reason
  )
  returning * into v_assignment;

  perform public.write_club_audit_log(
    'POSITION_ASSIGNED',
    'volunteer_profile',
    p_profile_id,
    null,
    jsonb_build_object(
      'assignment_id', v_assignment.id,
      'target_volunteer', p_profile_id,
      'new_position', p_position_id,
      'closed_previous_core_positions', v_closed_count,
      'reason', v_reason
    )
  );

  return query select v_assignment.id, v_assignment.status;
end;
$$;

create or replace function public.restore_club_position(p_position_id uuid, p_reason text)
returns table(position_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_position public.club_positions%rowtype;
begin
  if v_actor is null or not public.can_manage_club_positions() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'Reason is required' using errcode = '22023';
  end if;

  select * into v_position
  from public.club_positions
  where id = p_position_id
  for update;

  if not found then
    raise exception 'Club position not found' using errcode = 'P0002';
  end if;

  if v_position.status <> 'archived' or v_position.archived_at is null then
    raise exception 'Only archived positions can be restored' using errcode = '22023';
  end if;

  update public.club_positions
  set status = 'active', archived_at = null
  where id = p_position_id;

  perform public.write_club_audit_log(
    'POSITION_RESTORED',
    'club_position',
    p_position_id,
    null,
    jsonb_build_object('previous_status', v_position.status, 'slug', v_position.slug, 'reason', btrim(p_reason))
  );

  return query select p_position_id, 'active'::text;
end;
$$;

create or replace function public.end_club_position(
  p_assignment_id uuid,
  p_term_end date default current_date,
  p_reason text default null
)
returns table(assignment_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.volunteer_club_positions%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_actor is null or not public.can_manage_club_positions() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if v_reason is null then
    raise exception 'Reason is required' using errcode = '22023';
  end if;

  select * into v_assignment
  from public.volunteer_club_positions
  where id = p_assignment_id
  for update;

  if not found then
    raise exception 'Position assignment not found' using errcode = 'P0002';
  end if;

  if v_assignment.volunteer_profile_id = v_actor then
    raise exception 'Self position ending is not allowed' using errcode = '42501';
  end if;

  if v_assignment.status <> 'active' then
    raise exception 'Only active assignments can be ended' using errcode = '22023';
  end if;

  update public.volunteer_club_positions
  set status = 'ended',
      is_primary = false,
      term_end = coalesce(p_term_end, current_date),
      ended_by = v_actor,
      ended_at = now(),
      reason = v_reason
  where id = p_assignment_id;

  perform public.write_club_audit_log(
    'POSITION_ENDED',
    'volunteer_profile',
    v_assignment.volunteer_profile_id,
    null,
    jsonb_build_object(
      'assignment_id', p_assignment_id,
      'target_volunteer', v_assignment.volunteer_profile_id,
      'old_position', v_assignment.club_position_id,
      'reason', v_reason
    )
  );

  return query select p_assignment_id, 'ended'::text;
end;
$$;

create or replace function public.transfer_club_position(
  p_current_assignment_id uuid,
  p_new_position_id uuid,
  p_term_start date default current_date,
  p_reason text default null
)
returns table(ended_assignment_id uuid, new_assignment_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_current public.volunteer_club_positions%rowtype;
  v_new_assignment_id uuid;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_actor is null or not public.can_manage_club_positions() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if v_reason is null then
    raise exception 'Reason is required' using errcode = '22023';
  end if;

  select * into v_current
  from public.volunteer_club_positions
  where id = p_current_assignment_id
  for update;

  if not found then
    raise exception 'Current position assignment not found' using errcode = 'P0002';
  end if;

  if v_current.status <> 'active' then
    raise exception 'Only active assignments can be transferred' using errcode = '22023';
  end if;

  perform public.end_club_position(p_current_assignment_id, coalesce(p_term_start, current_date), v_reason);

  select assigned.assignment_id into v_new_assignment_id
  from public.assign_club_position(
    v_current.volunteer_profile_id,
    p_new_position_id,
    true,
    coalesce(p_term_start, current_date),
    v_reason
  ) assigned;

  perform public.write_club_audit_log(
    'POSITION_TRANSFERRED',
    'volunteer_profile',
    v_current.volunteer_profile_id,
    null,
    jsonb_build_object(
      'target_volunteer', v_current.volunteer_profile_id,
      'old_assignment_id', p_current_assignment_id,
      'new_assignment_id', v_new_assignment_id,
      'old_position', v_current.club_position_id,
      'new_position', p_new_position_id,
      'reason', v_reason
    )
  );

  return query select p_current_assignment_id, v_new_assignment_id, 'active'::text;
end;
$$;

create or replace function public.revoke_volunteer_club_position(
  p_assignment_id uuid,
  p_reason text
)
returns table(assignment_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.volunteer_club_positions%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_actor is null or not public.can_manage_club_positions() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if v_reason is null then
    raise exception 'Reason is required' using errcode = '22023';
  end if;

  select * into v_assignment
  from public.volunteer_club_positions
  where id = p_assignment_id
  for update;

  if not found then
    raise exception 'Position assignment not found' using errcode = 'P0002';
  end if;

  if v_assignment.volunteer_profile_id = v_actor then
    raise exception 'Self position revocation is not allowed' using errcode = '42501';
  end if;

  update public.volunteer_club_positions
  set status = 'revoked',
      is_primary = false,
      revoked_by = v_actor,
      revoked_at = now(),
      reason = v_reason
  where id = p_assignment_id;

  perform public.write_club_audit_log(
    'POSITION_REVOKED',
    'volunteer_profile',
    v_assignment.volunteer_profile_id,
    null,
    jsonb_build_object(
      'assignment_id', p_assignment_id,
      'target_volunteer', v_assignment.volunteer_profile_id,
      'old_position', v_assignment.club_position_id,
      'reason', v_reason
    )
  );

  return query select p_assignment_id, 'revoked'::text;
end;
$$;

create or replace function public.setup_staff_access(
  p_profile_id uuid,
  p_template_key text,
  p_department_id uuid default null,
  p_reason text default 'Staff setup completed through guided administration'
)
returns table(
  profile_id uuid,
  account_status text,
  onboarding_status text,
  official_position text,
  website_access text,
  department_name text,
  department_role text,
  profile_was_approved boolean,
  position_was_assigned boolean,
  platform_role_was_assigned boolean,
  department_role_was_assigned boolean
)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_profile public.volunteer_profiles%rowtype;
  v_position public.club_positions%rowtype;
  v_department public.club_departments%rowtype;
  v_membership public.volunteer_department_memberships%rowtype;
  v_previous_membership public.volunteer_department_memberships%rowtype;
  v_position_slug text;
  v_department_slug text;
  v_department_role text;
  v_existing_membership_id uuid;
  v_is_primary boolean := true;
  v_reason text := coalesce(nullif(btrim(p_reason), ''), 'Staff setup completed through guided administration');
  v_previous_account_status text;
  v_profile_was_approved boolean := false;
  v_position_was_assigned boolean := false;
  v_department_role_was_assigned boolean := false;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if not public.can_manage_volunteers() or not public.can_manage_club_positions() then
    raise exception 'Not authorized to configure staff access' using errcode = '42501';
  end if;

  if p_profile_id = v_actor then
    raise exception 'Self-escalation is not allowed in guided staff setup' using errcode = '42501';
  end if;

  select mapping.position_slug, mapping.department_slug, mapping.department_role
  into v_position_slug, v_department_slug, v_department_role
  from (values
    ('president', 'president', null::text, null::text),
    ('vice-president', 'vice-president', null, null),
    ('assistant-vice-president', 'assistant-vice-president', null, null),
    ('general-secretary', 'general-secretary', null, null),
    ('treasurer', 'treasurer', null, null),
    ('head-blood', 'head-blood', 'blood', 'department_head'),
    ('head-volunteer', 'head-volunteer', 'volunteer-management', 'department_head'),
    ('deputy-volunteer', 'deputy-volunteer', 'volunteer-management', 'deputy_head'),
    ('head-marketing', 'head-marketing', 'marketing', 'department_head'),
    ('deputy-marketing', 'deputy-marketing', 'marketing', 'deputy_head'),
    ('head-logistics', 'head-logistics', 'logistics', 'department_head'),
    ('deputy-logistics', 'deputy-logistics', 'logistics', 'deputy_head'),
    ('head-event-management', 'head-event-management', 'event-management', 'department_head'),
    ('deputy-event-management', 'deputy-event-management', 'event-management', 'deputy_head'),
    ('head-graphics', 'head-graphics', 'graphics-creative', 'department_head'),
    ('head-public-relations', 'head-public-relations', 'public-relations', 'department_head'),
    ('deputy-public-relations', 'deputy-public-relations', 'public-relations', 'deputy_head'),
    ('executive-member-blood', 'executive-member-blood', 'blood', 'executive'),
    ('executive-member-volunteer-management', 'executive-member-volunteer-management', 'volunteer-management', 'executive'),
    ('executive-member-marketing', 'executive-member-marketing', 'marketing', 'executive'),
    ('executive-member-logistics', 'executive-member-logistics', 'logistics', 'executive'),
    ('executive-member-event-management', 'executive-member-event-management', 'event-management', 'executive'),
    ('executive-member-graphics-creative', 'executive-member-graphics-creative', 'graphics-creative', 'executive'),
    ('executive-member-public-relations', 'executive-member-public-relations', 'public-relations', 'executive'),
    ('executive-member-general-support', 'executive-member-general-support', null, null)
  ) as mapping(template_key, position_slug, department_slug, department_role)
  where mapping.template_key = p_template_key;

  if not found then
    raise exception 'Unsupported staff setup template' using errcode = '22023';
  end if;

  select * into v_profile
  from public.volunteer_profiles
  where id = p_profile_id
  for update;

  if not found then
    raise exception 'Volunteer profile not found' using errcode = 'P0002';
  end if;

  if v_profile.archived_at is not null or v_profile.account_status in ('archived', 'suspended') then
    raise exception 'Archived or suspended profile cannot be configured' using errcode = '22023';
  end if;

  if v_department_slug is not null then
    select * into v_department
    from public.club_departments
    where slug = v_department_slug
      and status = 'active'
      and archived_at is null;

    if not found then
      raise exception 'Department must be active' using errcode = '22023';
    end if;

    if p_department_id is not null and p_department_id <> v_department.id then
      raise exception 'Selected department does not match the staff template' using errcode = '22023';
    end if;
  elsif p_department_id is not null then
    raise exception 'This staff setup template does not accept a department' using errcode = '22023';
  end if;

  select * into v_position
  from public.club_positions
  where slug = v_position_slug
    and status = 'active'
    and archived_at is null;

  if not found then
    raise exception 'Official position is not active' using errcode = '22023';
  end if;

  if v_profile.account_status <> 'approved' or v_profile.onboarding_status <> 'approved' then
    if v_profile.onboarding_status not in ('submitted', 'under_review', 'approved') then
      raise exception 'Profile is not ready for approval' using errcode = '22023';
    end if;

    v_previous_account_status := v_profile.account_status;

    update public.volunteer_profiles
    set account_status = 'approved',
        onboarding_status = 'approved',
        approved_at = now(),
        approved_by = v_actor,
        rejected_at = null,
        rejected_by = null,
        rejection_reason = null,
        suspended_at = null,
        suspended_by = null,
        suspension_reason = null,
        joined_at = coalesce(joined_at, now())
    where id = p_profile_id
    returning * into v_profile;

    insert into public.volunteer_status_history (
      volunteer_profile_id, previous_status, new_status, changed_by, reason
    ) values (
      p_profile_id, v_previous_account_status, 'approved', v_actor, v_reason
    );

    v_profile_was_approved := true;
  end if;

  if not exists (
    select 1 from public.volunteer_club_positions
    where volunteer_profile_id = p_profile_id
      and club_position_id = v_position.id
      and status = 'active'
  ) then
    select not exists (
      select 1 from public.volunteer_club_positions
      where volunteer_profile_id = p_profile_id
        and status = 'active'
        and is_primary = true
    ) into v_is_primary;

    perform public.assign_club_position(
      p_profile_id,
      v_position.id,
      v_is_primary,
      current_date,
      v_reason
    );
    v_position_was_assigned := true;
  end if;

  if v_department_role is not null then
    select id into v_existing_membership_id
    from public.volunteer_department_memberships
    where volunteer_profile_id = p_profile_id
      and department_id = v_department.id
    for update;

    if v_existing_membership_id is null then
      insert into public.volunteer_department_memberships (
        volunteer_profile_id, department_id, department_role,
        membership_status, is_primary, requested_at, approved_at, approved_by
      ) values (
        p_profile_id, v_department.id, v_department_role,
        'approved',
        not exists (
          select 1 from public.volunteer_department_memberships
          where volunteer_profile_id = p_profile_id
        ),
        now(), now(), v_actor
      ) returning * into v_membership;

      insert into public.department_membership_history (
        department_membership_id, previous_status, new_status,
        previous_role, new_role, changed_by, reason
      ) values (
        v_membership.id, null, 'approved', null,
        v_department_role, v_actor, v_reason
      );
      v_department_role_was_assigned := true;
    else
      select * into v_previous_membership
      from public.volunteer_department_memberships
      where id = v_existing_membership_id;

      update public.volunteer_department_memberships
      set department_role = v_department_role,
          membership_status = 'approved',
          approved_at = coalesce(approved_at, now()),
          approved_by = coalesce(approved_by, v_actor),
          rejected_at = null,
          rejected_by = null,
          rejection_reason = null,
          suspended_at = null,
          suspended_by = null,
          suspension_reason = null,
          removed_at = null,
          removed_by = null,
          removal_reason = null
      where id = v_existing_membership_id
      returning * into v_membership;

      if v_previous_membership.membership_status is distinct from v_membership.membership_status
        or v_previous_membership.department_role is distinct from v_membership.department_role then
        insert into public.department_membership_history (
          department_membership_id, previous_status, new_status,
          previous_role, new_role, changed_by, reason
        ) values (
          v_membership.id,
          v_previous_membership.membership_status,
          v_membership.membership_status,
          v_previous_membership.department_role,
          v_membership.department_role,
          v_actor,
          v_reason
        );
        v_department_role_was_assigned := true;
      end if;
    end if;
  end if;

  perform public.write_club_audit_log(
    'staff_setup.complete',
    'volunteer_profile',
    p_profile_id,
    case when v_department.id is null then null else v_department.id end,
    jsonb_build_object(
      'template', p_template_key,
      'official_position', v_position_slug,
      'website_access', null,
      'department_slug', v_department_slug,
      'department_role', v_department_role,
      'profile_approved', v_profile_was_approved,
      'position_assigned', v_position_was_assigned,
      'platform_role_assigned', false,
      'department_role_assigned', v_department_role_was_assigned
    )
  );

  return query select
    p_profile_id,
    v_profile.account_status,
    v_profile.onboarding_status,
    v_position_slug,
    null::text,
    case when v_department.id is null then null else v_department.name end,
    v_department_role,
    v_profile_was_approved,
    v_position_was_assigned,
    false,
    v_department_role_was_assigned;
end;
$$;

revoke all on function public.setup_staff_access(uuid, text, uuid, text) from anon, public;
grant execute on function public.setup_staff_access(uuid, text, uuid, text) to authenticated;

select public.write_club_audit_log(
  'access_governance.cm42_club_admin_retired',
  'permission_policy',
  null,
  null,
  jsonb_build_object(
    'phase', 'CM-4.2',
    'reason', 'Operational authority now comes from official positions and approved department memberships; historical club_admin rows are retained for audit.'
  )
);
