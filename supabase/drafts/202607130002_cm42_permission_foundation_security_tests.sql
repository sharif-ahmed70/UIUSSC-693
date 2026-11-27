-- CM-4.2 authenticated acceptance checks. All data changes are rolled back.

begin;

do $$
declare
  v_president_profile uuid;
  v_president_auth uuid;
  v_president_assignment uuid;
  v_target_profile uuid;
  v_target_position uuid;
  v_super_profile uuid;
  v_super_auth uuid;
  v_head_profile uuid;
  v_head_auth uuid;
  v_head_department uuid;
  v_other_department uuid;
begin
  select profile.id, profile.auth_user_id, assignment.id
  into v_president_profile, v_president_auth, v_president_assignment
  from public.volunteer_profiles profile
  join public.volunteer_club_positions assignment
    on assignment.volunteer_profile_id = profile.id
   and assignment.status = 'active'
  join public.club_positions position
    on position.id = assignment.club_position_id
   and position.slug = 'president'
  where profile.account_status = 'approved'
    and profile.onboarding_status = 'approved'
    and profile.archived_at is null
  limit 1;

  if v_president_profile is null then
    raise exception 'CM-4.2 acceptance requires an active approved President fixture';
  end if;

  -- Remove legacy platform authority inside this rollback-only test.
  update public.volunteer_platform_roles
  set status = 'revoked', revoked_at = now(), revocation_reason = 'CM-4.2 rollback-only test'
  where volunteer_profile_id = v_president_profile
    and status = 'active';

  perform set_config('request.jwt.claim.sub', v_president_auth::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_president_auth::text, 'role', 'authenticated')::text, true);

  if not public.is_current_operational_president() then
    raise exception 'President position did not provide operational President authority without club_admin';
  end if;

  if not public.can_manage_volunteers() then
    raise exception 'President cannot approve panel members through user.approve';
  end if;

  if not public.can_manage_club_positions() then
    raise exception 'President cannot assign positions through committee.manage_positions';
  end if;

  select profile.id into v_target_profile
  from public.volunteer_profiles profile
  where profile.id <> v_president_profile
    and profile.account_status = 'approved'
    and profile.onboarding_status = 'approved'
    and profile.archived_at is null
  limit 1;

  select position.id into v_target_position
  from public.club_positions position
  where position.status = 'active'
    and position.archived_at is null
    and position.is_core_panel = false
    and not exists (
      select 1 from public.volunteer_club_positions assignment
      where assignment.volunteer_profile_id = v_target_profile
        and assignment.club_position_id = position.id
        and assignment.status = 'active'
    )
  limit 1;

  if v_target_profile is null or v_target_position is null then
    raise exception 'CM-4.2 acceptance requires an approved target and available non-core position';
  end if;

  perform public.assign_club_position(
    v_target_profile,
    v_target_position,
    false,
    current_date,
    'CM-4.2 rollback-only President assignment test'
  );

  -- Revocation must immediately remove position-derived authority.
  update public.volunteer_club_positions
  set status = 'revoked', is_primary = false, revoked_at = now()
  where id = v_president_assignment;

  if public.is_current_operational_president() or public.can_manage_club_positions() then
    raise exception 'Revoked President position retained operational authority';
  end if;

  -- Restore a pre-existing Super Admin grant if the President also holds it.
  update public.volunteer_platform_roles
  set status = 'active', revoked_at = null, revoked_by = null, revocation_reason = null
  where volunteer_profile_id = v_president_profile
    and role = 'super_admin'
    and revocation_reason = 'CM-4.2 rollback-only test';

  select profile.id, profile.auth_user_id
  into v_super_profile, v_super_auth
  from public.volunteer_profiles profile
  join public.volunteer_platform_roles role
    on role.volunteer_profile_id = profile.id
   and role.role = 'super_admin'
   and role.status = 'active'
  where profile.account_status = 'approved'
    and profile.onboarding_status = 'approved'
    and profile.archived_at is null
  limit 1;

  if v_super_profile is null then
    raise exception 'CM-4.2 acceptance requires an active approved Super Admin fixture';
  end if;

  perform set_config('request.jwt.claim.sub', v_super_auth::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_super_auth::text, 'role', 'authenticated')::text, true);

  if not public.can_manage_club_positions() or not public.can_manage_platform_roles() then
    raise exception 'Super Admin lost root position or platform-role control';
  end if;

  select profile.id, profile.auth_user_id, membership.department_id
  into v_head_profile, v_head_auth, v_head_department
  from public.volunteer_profiles profile
  join public.volunteer_department_memberships membership
    on membership.volunteer_profile_id = profile.id
   and membership.membership_status = 'approved'
   and membership.department_role = 'department_head'
  where profile.account_status = 'approved'
    and profile.onboarding_status = 'approved'
    and profile.archived_at is null
  limit 1;

  if v_head_profile is null then
    v_head_auth := gen_random_uuid();
    v_head_profile := gen_random_uuid();

    insert into auth.users (
      id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) values (
      v_head_auth,
      'authenticated',
      'authenticated',
      'cm42-department-head@example.invalid',
      '{}'::jsonb,
      '{}'::jsonb,
      now(),
      now()
    );

    insert into public.volunteer_profiles (
      id, auth_user_id, full_name, student_id, email,
      account_status, onboarding_status, approved_at, approved_by
    ) values (
      v_head_profile,
      v_head_auth,
      'CM-4.2 Department Head',
      'CM42-DEPARTMENT-HEAD',
      'cm42-department-head@example.invalid',
      'approved',
      'approved',
      now(),
      v_super_profile
    );

    select department.id into v_head_department
    from public.club_departments department
    where department.status = 'active'
      and department.archived_at is null
      and not exists (
        select 1 from public.volunteer_department_memberships membership
        where membership.department_id = department.id
          and membership.department_role = 'department_head'
          and membership.membership_status = 'approved'
      )
      and not exists (
        select 1 from public.volunteer_department_memberships membership
        where membership.department_id = department.id
          and membership.volunteer_profile_id = v_head_profile
      )
    limit 1;

    if v_head_department is null then
      raise exception 'CM-4.2 acceptance requires an available department fixture';
    end if;

    insert into public.volunteer_department_memberships (
      volunteer_profile_id,
      department_id,
      department_role,
      membership_status,
      is_primary,
      requested_at,
      approved_at,
      approved_by
    ) values (
      v_head_profile,
      v_head_department,
      'department_head',
      'approved',
      false,
      now(),
      now(),
      v_super_profile
    );
  end if;

  select id into v_other_department
  from public.club_departments
  where id <> v_head_department
    and status = 'active'
    and archived_at is null
  limit 1;

  if v_other_department is null then
    raise exception 'CM-4.2 acceptance requires a second active department fixture';
  end if;

  update public.volunteer_platform_roles
  set status = 'revoked', revoked_at = now(), revocation_reason = 'CM-4.2 rollback-only test'
  where volunteer_profile_id = v_head_profile
    and status = 'active';

  perform set_config('request.jwt.claim.sub', v_head_auth::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_head_auth::text, 'role', 'authenticated')::text, true);

  if not public.has_effective_permission('department.manage_members', 'department', v_head_department) then
    raise exception 'Department Head lacks own-department authority';
  end if;

  if public.has_effective_permission('department.manage_members', 'department', v_other_department) then
    raise exception 'Department Head can manage another department';
  end if;
end;
$$;

rollback;
