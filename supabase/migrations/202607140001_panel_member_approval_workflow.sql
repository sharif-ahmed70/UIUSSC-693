-- Phase 2B: verified Panel Member approval through positions and department membership.

alter table public.club_positions
  add column if not exists panel_registration_enabled boolean not null default false,
  add column if not exists registration_department_id uuid references public.club_departments(id) on delete restrict,
  add column if not exists registration_department_role text;

alter table public.club_positions
  drop constraint if exists club_positions_registration_department_role_check,
  drop constraint if exists club_positions_registration_department_pair_check;

alter table public.club_positions
  add constraint club_positions_registration_department_role_check
    check (registration_department_role is null or registration_department_role in ('department_head', 'deputy_head', 'executive')),
  add constraint club_positions_registration_department_pair_check
    check (
      (registration_department_id is null and registration_department_role is null)
      or (registration_department_id is not null and registration_department_role is not null)
    );

update public.club_positions
set panel_registration_enabled = false,
    registration_department_id = null,
    registration_department_role = null;

update public.club_positions position
set panel_registration_enabled = true,
    registration_department_id = department.id,
    registration_department_role = mapping.department_role
from (
  values
    ('president', null::text, null::text),
    ('vice-president', null, null),
    ('assistant-vice-president', null, null),
    ('general-secretary', null, null),
    ('treasurer', null, null),
    ('head-blood', 'blood', 'department_head'),
    ('head-volunteer', 'volunteer-management', 'department_head'),
    ('deputy-volunteer', 'volunteer-management', 'deputy_head'),
    ('head-marketing', 'marketing', 'department_head'),
    ('deputy-marketing', 'marketing', 'deputy_head'),
    ('head-logistics', 'logistics', 'department_head'),
    ('deputy-logistics', 'logistics', 'deputy_head'),
    ('head-event-management', 'event-management', 'department_head'),
    ('deputy-event-management', 'event-management', 'deputy_head'),
    ('head-graphics', 'graphics-creative', 'department_head'),
    ('head-public-relations', 'public-relations', 'department_head'),
    ('deputy-public-relations', 'public-relations', 'deputy_head'),
    ('executive-members', null, null),
    ('executive-member-blood', 'blood', 'executive'),
    ('executive-member-volunteer-management', 'volunteer-management', 'executive'),
    ('executive-member-marketing', 'marketing', 'executive'),
    ('executive-member-logistics', 'logistics', 'executive'),
    ('executive-member-event-management', 'event-management', 'executive'),
    ('executive-member-graphics-creative', 'graphics-creative', 'executive'),
    ('executive-member-public-relations', 'public-relations', 'executive'),
    ('executive-member-general-support', null, null)
) as mapping(position_slug, department_slug, department_role)
left join public.club_departments department
  on department.slug = mapping.department_slug
 and department.status = 'active'
 and department.archived_at is null
where position.slug = mapping.position_slug
  and (mapping.department_slug is null or department.id is not null);

create index if not exists club_positions_panel_registration_idx
on public.club_positions (display_order, id)
where panel_registration_enabled = true
  and status = 'active'
  and archived_at is null;

grant select (panel_registration_enabled) on public.club_positions to anon, authenticated;

alter table public.membership_applications
  add column if not exists reviewed_by uuid references public.volunteer_profiles(id) on delete set null;

grant select (reviewed_by) on public.membership_applications to authenticated;

drop trigger if exists prevent_unimplemented_panel_approval on public.membership_applications;
drop function if exists public.prevent_unimplemented_panel_approval();

create or replace function public.enforce_panel_registration_request()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_position public.club_positions%rowtype;
begin
  if new.registration_type is null then
    return new;
  end if;

  if new.registration_type = 'general_member' then
    if new.requested_position_id is not null or new.requested_department_id is not null then
      raise exception 'General Member registration cannot request panel access' using errcode = '22023';
    end if;
    return new;
  end if;

  if new.registration_type <> 'panel_member' then
    raise exception 'Invalid registration type' using errcode = '22023';
  end if;

  select position.* into v_position
  from public.club_positions position
  where position.id = new.requested_position_id
    and position.panel_registration_enabled = true
    and position.status = 'active'
    and position.archived_at is null;

  if not found then
    raise exception 'Requested position is not available for Panel Member registration' using errcode = '22023';
  end if;

  if v_position.registration_department_id is distinct from new.requested_department_id then
    raise exception 'Requested department is not authorized for this position' using errcode = '22023';
  end if;

  if v_position.registration_department_id is not null and not exists (
    select 1 from public.club_departments department
    where department.id = v_position.registration_department_id
      and department.status = 'active'
      and department.archived_at is null
  ) then
    raise exception 'Requested department is not active' using errcode = '22023';
  end if;

  return new;
end;
$$;

drop trigger if exists enforce_panel_registration_request_trigger on public.membership_applications;
create trigger enforce_panel_registration_request_trigger
before insert or update of registration_type, requested_position_id, requested_department_id
on public.membership_applications
for each row execute function public.enforce_panel_registration_request();

revoke all on function public.enforce_panel_registration_request() from anon, authenticated, public;

create or replace function public.can_review_panel_approvals()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.has_active_platform_role('super_admin')
    or (
      public.is_current_operational_president()
      and public.has_effective_permission('user.approve', 'global', null)
    )
$$;

revoke all on function public.can_review_panel_approvals() from anon, public;
grant execute on function public.can_review_panel_approvals() to authenticated;

create or replace function public.list_panel_approval_requests(
  p_status text default 'pending_panel_approval'
)
returns table(
  application_id uuid,
  applicant_name text,
  official_email text,
  student_id text,
  requested_position_id uuid,
  requested_position_name text,
  requested_department_id uuid,
  requested_department_name text,
  email_verified boolean,
  phone_verified boolean,
  verification_status text,
  request_status text,
  requested_at timestamptz,
  volunteer_profile_id uuid
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.can_review_panel_approvals() then
    raise exception 'Not authorized to review Panel Member requests' using errcode = '42501';
  end if;

  if p_status is not null and p_status not in ('pending_panel_approval', 'approved', 'rejected') then
    raise exception 'Invalid Panel Member request status' using errcode = '22023';
  end if;

  return query
  select
    application.id,
    application.full_name,
    application.email,
    application.student_id,
    application.requested_position_id,
    position.name,
    application.requested_department_id,
    department.name,
    application.email_verified_at is not null,
    application.phone_verified_at is not null,
    case
      when application.email_verified_at is not null and application.phone_verified_at is not null then 'verified'
      else 'incomplete'
    end,
    application.status,
    application.submitted_at,
    application.volunteer_profile_id
  from public.membership_applications application
  join public.club_positions position on position.id = application.requested_position_id
  left join public.club_departments department on department.id = application.requested_department_id
  where application.registration_type = 'panel_member'
    and (p_status is null or application.status = p_status)
  order by application.submitted_at asc;
end;
$$;

revoke all on function public.list_panel_approval_requests(text) from anon, public;
grant execute on function public.list_panel_approval_requests(text) to authenticated;

create or replace function public.review_panel_member_registration(
  p_application_id uuid,
  p_decision text,
  p_reason text default null
)
returns table(
  application_id uuid,
  application_status text,
  volunteer_profile_id uuid,
  position_assignment_id uuid,
  department_membership_id uuid,
  notification_id uuid
)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_application public.membership_applications%rowtype;
  v_profile public.volunteer_profiles%rowtype;
  v_auth_user auth.users%rowtype;
  v_position public.club_positions%rowtype;
  v_membership public.volunteer_department_memberships%rowtype;
  v_previous_membership public.volunteer_department_memberships%rowtype;
  v_assignment_id uuid;
  v_membership_id uuid;
  v_notification_id uuid;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_is_primary boolean;
begin
  if v_actor is null or not public.can_review_panel_approvals() then
    raise exception 'Not authorized to review Panel Member requests' using errcode = '42501';
  end if;

  if p_decision not in ('approved', 'rejected') then
    raise exception 'Decision must be approved or rejected' using errcode = '22023';
  end if;

  if p_decision = 'rejected' and v_reason is null then
    raise exception 'Rejection reason is required' using errcode = '22023';
  end if;

  select application.* into v_application
  from public.membership_applications application
  where application.id = p_application_id
  for update;

  if not found then
    raise exception 'Panel Member request not found' using errcode = 'P0002';
  end if;

  if v_application.registration_type <> 'panel_member'
    or v_application.status <> 'pending_panel_approval' then
    raise exception 'Only pending Panel Member requests can be reviewed' using errcode = '22023';
  end if;

  if v_application.volunteer_profile_id is null
    or v_application.auth_user_id is null
    or v_application.email_verified_at is null
    or v_application.phone_verified_at is null then
    raise exception 'Verified Panel Member identity is incomplete' using errcode = '42501';
  end if;

  select profile.* into v_profile
  from public.volunteer_profiles profile
  where profile.id = v_application.volunteer_profile_id
    and profile.auth_user_id = v_application.auth_user_id
  for update;

  if not found then
    raise exception 'Linked volunteer profile not found' using errcode = 'P0002';
  end if;

  if v_profile.id = v_actor then
    raise exception 'Self-approval is not allowed' using errcode = '42501';
  end if;

  if v_profile.member_category <> 'panel_member'
    or v_profile.account_status <> 'pending'
    or v_profile.onboarding_status <> 'submitted'
    or v_profile.archived_at is not null then
    raise exception 'Panel Member profile is not eligible for review' using errcode = '22023';
  end if;

  select auth_user.* into v_auth_user
  from auth.users auth_user
  where auth_user.id = v_application.auth_user_id;

  if not found
    or v_auth_user.email_confirmed_at is null
    or v_auth_user.phone_confirmed_at is null
    or lower(btrim(coalesce(v_auth_user.email, ''))) <> lower(btrim(v_application.email))
    or regexp_replace(coalesce(v_auth_user.phone, ''), '[^0-9+]', '', 'g')
      <> regexp_replace(coalesce(v_application.phone, ''), '[^0-9+]', '', 'g') then
    raise exception 'Email and phone verification could not be confirmed' using errcode = '42501';
  end if;

  select position.* into v_position
  from public.club_positions position
  where position.id = v_application.requested_position_id
    and position.panel_registration_enabled = true
    and position.status = 'active'
    and position.archived_at is null
  for update;

  if not found then
    raise exception 'Requested position is not active or eligible' using errcode = '22023';
  end if;

  if v_position.registration_department_id is distinct from v_application.requested_department_id then
    raise exception 'Requested department is not authorized for this position' using errcode = '22023';
  end if;

  if v_position.registration_department_id is not null and not exists (
    select 1 from public.club_departments department
    where department.id = v_position.registration_department_id
      and department.status = 'active'
      and department.archived_at is null
  ) then
    raise exception 'Requested department is not active' using errcode = '22023';
  end if;

  if p_decision = 'rejected' then
    update public.membership_applications
    set status = 'rejected',
        reviewed_at = now(),
        reviewed_by = v_actor,
        admin_notes = v_reason
    where id = v_application.id;

    update public.volunteer_profiles
    set account_status = 'rejected',
        onboarding_status = 'rejected',
        rejected_at = now(),
        rejected_by = v_actor,
        rejection_reason = v_reason
    where id = v_profile.id;

    insert into public.membership_application_status_history (
      membership_application_id, previous_status, new_status, changed_by, reason
    ) values (
      v_application.id, v_application.status, 'rejected', v_actor, v_reason
    );

    insert into public.volunteer_status_history (
      volunteer_profile_id, previous_status, new_status, changed_by, reason
    ) values (
      v_profile.id, v_profile.account_status, 'rejected', v_actor, v_reason
    );

    perform public.ensure_notification_preferences(v_profile.id);
    if public.notification_category_enabled(v_profile.id, 'APPROVAL') then
      insert into public.notifications (
        recipient_profile_id, title, message, category, priority,
        related_module, related_record_id, action_url
      ) values (
        v_profile.id,
        'Panel Member Request Update',
        'Your Panel Member request was not approved. Review the decision details or contact UIUSSC administration.',
        'APPROVAL',
        'NORMAL',
        'panel_registration',
        v_application.id,
        '/register'
      ) returning id into v_notification_id;
    end if;

    perform public.write_club_audit_log(
      'PANEL_MEMBER_REJECTED',
      'membership_application',
      v_application.id,
      v_application.requested_department_id,
      jsonb_build_object(
        'target_profile_id', v_profile.id,
        'requested_position_id', v_application.requested_position_id,
        'reason', v_reason
      )
    );

    return query select
      v_application.id, 'rejected'::text, v_profile.id,
      null::uuid, null::uuid, v_notification_id;
    return;
  end if;

  update public.volunteer_profiles
  set account_status = 'approved',
      onboarding_status = 'approved',
      approved_at = now(),
      approved_by = v_actor,
      joined_at = coalesce(joined_at, now()),
      rejected_at = null,
      rejected_by = null,
      rejection_reason = null
  where id = v_profile.id;

  insert into public.volunteer_status_history (
    volunteer_profile_id, previous_status, new_status, changed_by, reason
  ) values (
    v_profile.id,
    v_profile.account_status,
    'approved',
    v_actor,
    coalesce(v_reason, 'Panel Member request approved')
  );

  select assignment.assignment_id into v_assignment_id
  from public.assign_club_position(
    v_profile.id,
    v_position.id,
    true,
    current_date,
    coalesce(v_reason, 'Approved Panel Member registration')
  ) assignment;

  if v_position.registration_department_id is not null then
    select membership.* into v_previous_membership
    from public.volunteer_department_memberships membership
    where membership.volunteer_profile_id = v_profile.id
      and membership.department_id = v_position.registration_department_id
    for update;

    if not found then
      select not exists (
        select 1 from public.volunteer_department_memberships membership
        where membership.volunteer_profile_id = v_profile.id
          and membership.membership_status = 'approved'
      ) into v_is_primary;

      insert into public.volunteer_department_memberships (
        volunteer_profile_id, department_id, department_role,
        membership_status, is_primary, requested_at, approved_at, approved_by
      ) values (
        v_profile.id,
        v_position.registration_department_id,
        v_position.registration_department_role,
        'approved',
        v_is_primary,
        v_application.submitted_at,
        now(),
        v_actor
      ) returning * into v_membership;

      insert into public.department_membership_history (
        department_membership_id, previous_status, new_status,
        previous_role, new_role, changed_by, reason
      ) values (
        v_membership.id, null, 'approved', null,
        v_membership.department_role, v_actor,
        coalesce(v_reason, 'Approved Panel Member registration')
      );
    else
      update public.volunteer_department_memberships
      set department_role = v_position.registration_department_role,
          membership_status = 'approved',
          approved_at = now(),
          approved_by = v_actor,
          rejected_at = null,
          rejected_by = null,
          rejection_reason = null,
          suspended_at = null,
          suspended_by = null,
          suspension_reason = null,
          removed_at = null,
          removed_by = null,
          removal_reason = null
      where id = v_previous_membership.id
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
          coalesce(v_reason, 'Approved Panel Member registration')
        );
      end if;
    end if;

    v_membership_id := v_membership.id;

    perform public.write_club_audit_log(
      'PANEL_DEPARTMENT_MEMBERSHIP_APPROVED',
      'department_membership',
      v_membership.id,
      v_membership.department_id,
      jsonb_build_object(
        'target_profile_id', v_profile.id,
        'department_role', v_membership.department_role,
        'application_id', v_application.id
      )
    );
  end if;

  update public.membership_applications
  set status = 'approved',
      reviewed_at = now(),
      reviewed_by = v_actor,
      admin_notes = v_reason
  where id = v_application.id;

  insert into public.membership_application_status_history (
    membership_application_id, previous_status, new_status, changed_by, reason
  ) values (
    v_application.id,
    v_application.status,
    'approved',
    v_actor,
    coalesce(v_reason, 'Panel Member request approved')
  );

  perform public.ensure_notification_preferences(v_profile.id);
  v_notification_id := public.send_notification(
    v_profile.id,
    'Panel Membership Approved',
    format('Your request for %s has been approved. Your authorized UIUSSC workspace is now available.', v_position.name),
    'APPROVAL',
    'HIGH',
    'panel_registration',
    v_application.id,
    '/staff'
  );

  perform public.write_club_audit_log(
    'PANEL_MEMBER_APPROVED',
    'membership_application',
    v_application.id,
    v_application.requested_department_id,
    jsonb_build_object(
      'target_profile_id', v_profile.id,
      'position_assignment_id', v_assignment_id,
      'requested_position_id', v_position.id,
      'department_membership_id', v_membership_id,
      'notification_id', v_notification_id,
      'reason', v_reason
    )
  );

  return query select
    v_application.id,
    'approved'::text,
    v_profile.id,
    v_assignment_id,
    v_membership_id,
    v_notification_id;
end;
$$;

revoke all on function public.review_panel_member_registration(uuid, text, text) from anon, public;
grant execute on function public.review_panel_member_registration(uuid, text, text) to authenticated;

create or replace function public.review_membership_application(
  p_application_id uuid,
  p_status text,
  p_reason text default null,
  p_admin_notes text default null
)
returns table(application_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_application public.membership_applications%rowtype;
begin
  if v_actor is null or not public.can_review_membership_applications() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if p_status not in ('pending', 'approved', 'rejected', 'waitlisted', 'withdrawn') then
    raise exception 'Invalid membership application status' using errcode = '22023';
  end if;

  if p_status = 'rejected' and nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'Reason is required' using errcode = '22023';
  end if;

  select application.* into v_application
  from public.membership_applications application
  where application.id = p_application_id
  for update;

  if not found then
    raise exception 'Membership application not found' using errcode = 'P0002';
  end if;

  if v_application.registration_type = 'panel_member' then
    raise exception 'Panel Member requests require the Panel Approval workflow' using errcode = '42501';
  end if;

  update public.membership_applications
  set status = p_status,
      admin_notes = nullif(btrim(coalesce(p_admin_notes, admin_notes, '')), ''),
      reviewed_at = case when p_status = 'pending' then reviewed_at else now() end,
      reviewed_by = case when p_status = 'pending' then reviewed_by else v_actor end
  where id = p_application_id;

  insert into public.membership_application_status_history (
    membership_application_id, previous_status, new_status, changed_by, reason
  ) values (
    p_application_id,
    v_application.status,
    p_status,
    v_actor,
    nullif(btrim(coalesce(p_reason, '')), '')
  );

  perform public.write_club_audit_log(
    'membership_application.review',
    'membership_application',
    p_application_id,
    null,
    jsonb_build_object('previous_status', v_application.status, 'new_status', p_status)
  );

  return query select p_application_id, p_status;
end;
$$;

select public.write_club_audit_log(
  'registration.panel_approval_workflow_ready',
  'membership_application',
  null,
  null,
  jsonb_build_object(
    'phase', '2B',
    'authority', 'super_admin_or_active_president_user_approve',
    'access_sources', jsonb_build_array('club_position_permission_policies', 'department_role_permission_policies')
  )
);
