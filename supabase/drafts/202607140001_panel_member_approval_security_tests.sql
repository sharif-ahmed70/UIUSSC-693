-- Phase 2B authenticated workflow acceptance. All fixture data is rolled back.

begin;

do $$
declare
  v_general_auth uuid := gen_random_uuid();
  v_general_application uuid;
  v_general_profile uuid;
  v_panel_auth uuid := gen_random_uuid();
  v_panel_application uuid;
  v_panel_profile uuid;
  v_panel_position uuid;
  v_panel_department uuid;
  v_second_auth uuid := gen_random_uuid();
  v_second_application uuid;
  v_second_profile uuid;
  v_second_position uuid;
  v_second_department uuid;
  v_rejected_auth uuid := gen_random_uuid();
  v_rejected_application uuid;
  v_rejected_profile uuid;
  v_president_profile uuid;
  v_president_auth uuid;
  v_super_profile uuid;
  v_super_auth uuid;
  v_result record;
  v_count integer;
begin
  select position.id, position.registration_department_id
  into v_panel_position, v_panel_department
  from public.club_positions position
  where position.panel_registration_enabled = true
    and position.registration_department_role = 'executive'
    and position.status = 'active'
    and position.archived_at is null
    and not exists (
      select 1 from public.volunteer_club_positions assignment
      where assignment.club_position_id = position.id
        and assignment.status = 'active'
        and assignment.is_primary = true
    )
  order by position.display_order
  limit 1;

  select position.id, position.registration_department_id
  into v_second_position, v_second_department
  from public.club_positions position
  where position.panel_registration_enabled = true
    and position.registration_department_role = 'executive'
    and position.id <> v_panel_position
    and position.status = 'active'
    and position.archived_at is null
    and not exists (
      select 1 from public.volunteer_club_positions assignment
      where assignment.club_position_id = position.id
        and assignment.status = 'active'
        and assignment.is_primary = true
    )
  order by position.display_order
  limit 1;

  if v_panel_position is null or v_second_position is null then
    raise exception 'Two available official executive positions are required for Phase 2B acceptance';
  end if;

  -- General Member registration finalizes directly and never enters the panel queue.
  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_general_auth, 'authenticated', 'authenticated',
    'phase2b-general@student.uiu.ac.bd', '+8801710000001', now(), now(),
    '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 2B General Member',
      'phone', '+8801710000001',
      'student_id', 'PHASE2B-GENERAL',
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'general_member',
      'prior_membership_status', 'existing_club_member',
      'requested_position_id', '',
      'requested_department_id', ''
    ),
    now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_general_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase2b-general@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_general_auth::text, 'email', 'phase2b-general@student.uiu.ac.bd', 'role', 'authenticated')::text, true);
  perform public.finalize_uiussc_registration(null);

  select application.id, application.volunteer_profile_id
  into v_general_application, v_general_profile
  from public.membership_applications application
  where application.auth_user_id = v_general_auth;

  if not exists (
    select 1 from public.membership_applications application
    where application.id = v_general_application
      and application.registration_type = 'general_member'
      and application.status = 'approved'
  ) or exists (
    select 1 from public.volunteer_club_positions assignment
    where assignment.volunteer_profile_id = v_general_profile
  ) then
    raise exception 'General Member entered panel approval or received a position';
  end if;

  -- First verified Panel Member request remains pending until President review.
  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_panel_auth, 'authenticated', 'authenticated',
    'phase2b-panel@student.uiu.ac.bd', '+8801710000002', now(), now(),
    '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 2B Panel Member',
      'phone', '+8801710000002',
      'student_id', 'PHASE2B-PANEL',
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'panel_member',
      'prior_membership_status', 'existing_club_member',
      'requested_position_id', v_panel_position::text,
      'requested_department_id', v_panel_department::text
    ),
    now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_panel_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase2b-panel@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_panel_auth::text, 'email', 'phase2b-panel@student.uiu.ac.bd', 'role', 'authenticated')::text, true);
  perform public.finalize_uiussc_registration(null);

  select application.id, application.volunteer_profile_id
  into v_panel_application, v_panel_profile
  from public.membership_applications application
  where application.auth_user_id = v_panel_auth;

  if not exists (
    select 1 from public.membership_applications application
    where application.id = v_panel_application
      and application.status = 'pending_panel_approval'
  ) or exists (
    select 1 from public.volunteer_club_positions assignment
    where assignment.volunteer_profile_id = v_panel_profile
  ) then
    raise exception 'Verified Panel Member did not remain pending without access';
  end if;

  select profile.id, profile.auth_user_id
  into v_president_profile, v_president_auth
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
    raise exception 'An active approved President is required for Phase 2B acceptance';
  end if;

  update public.volunteer_platform_roles
  set status = 'revoked', revoked_at = now(), revocation_reason = 'Phase 2B rollback-only test'
  where volunteer_profile_id = v_president_profile
    and status = 'active';

  perform set_config('request.jwt.claim.sub', v_president_auth::text, true);
  perform set_config('request.jwt.claim.email', '', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_president_auth::text, 'role', 'authenticated')::text, true);

  if not public.can_review_panel_approvals() then
    raise exception 'President cannot review Panel Member requests without a platform role';
  end if;

  select * into v_result
  from public.review_panel_member_registration(
    v_panel_application,
    'approved',
    'Phase 2B President approval acceptance'
  );

  if v_result.application_status <> 'approved'
    or v_result.position_assignment_id is null
    or v_result.department_membership_id is null
    or v_result.notification_id is null then
    raise exception 'President approval transaction returned incomplete results';
  end if;

  if exists (
    select 1 from public.volunteer_platform_roles role
    where role.volunteer_profile_id = v_panel_profile
      and role.status = 'active'
  ) then
    raise exception 'Panel approval created a platform role';
  end if;

  perform set_config('request.jwt.claim.sub', v_panel_auth::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_panel_auth::text, 'role', 'authenticated')::text, true);

  if not public.has_effective_permission('department.view', 'department', v_panel_department) then
    raise exception 'Approved Panel Member did not receive department-policy access';
  end if;

  select count(*) into v_count
  from public.club_audit_logs log
  where log.actor_profile_id = v_president_profile
    and (
      (log.action = 'PANEL_MEMBER_APPROVED' and log.entity_id = v_panel_application)
      or (log.action = 'POSITION_ASSIGNED' and log.entity_id = v_panel_profile)
    );

  if v_count <> 2 then
    raise exception 'Panel approval audit events are incomplete: %', v_count;
  end if;

  -- Restore a Super Admin grant if the President also holds root access.
  update public.volunteer_platform_roles
  set status = 'active', revoked_at = null, revoked_by = null, revocation_reason = null
  where volunteer_profile_id = v_president_profile
    and role = 'super_admin'
    and revocation_reason = 'Phase 2B rollback-only test';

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
    raise exception 'An active Super Admin is required for Phase 2B acceptance';
  end if;

  -- Second Panel Member is approved by Super Admin.
  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_second_auth, 'authenticated', 'authenticated',
    'phase2b-super@student.uiu.ac.bd', '+8801710000003', now(), now(),
    '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 2B Super Approved',
      'phone', '+8801710000003',
      'student_id', 'PHASE2B-SUPER',
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'panel_member',
      'prior_membership_status', 'existing_club_member',
      'requested_position_id', v_second_position::text,
      'requested_department_id', v_second_department::text
    ),
    now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_second_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase2b-super@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_second_auth::text, 'email', 'phase2b-super@student.uiu.ac.bd', 'role', 'authenticated')::text, true);
  perform public.finalize_uiussc_registration(null);

  select application.id, application.volunteer_profile_id
  into v_second_application, v_second_profile
  from public.membership_applications application
  where application.auth_user_id = v_second_auth;

  perform set_config('request.jwt.claim.sub', v_super_auth::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_super_auth::text, 'role', 'authenticated')::text, true);
  perform public.review_panel_member_registration(v_second_application, 'approved', 'Phase 2B Super Admin acceptance');

  if not exists (
    select 1 from public.volunteer_club_positions assignment
    where assignment.volunteer_profile_id = v_second_profile
      and assignment.club_position_id = v_second_position
      and assignment.status = 'active'
  ) then
    raise exception 'Super Admin approval did not create position history';
  end if;

  -- A rejected verified request receives no position or department access.
  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_rejected_auth, 'authenticated', 'authenticated',
    'phase2b-rejected@student.uiu.ac.bd', '+8801710000004', now(), now(),
    '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 2B Rejected',
      'phone', '+8801710000004',
      'student_id', 'PHASE2B-REJECTED',
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'panel_member',
      'prior_membership_status', 'existing_club_member',
      'requested_position_id', v_panel_position::text,
      'requested_department_id', v_panel_department::text
    ),
    now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_rejected_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase2b-rejected@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_rejected_auth::text, 'email', 'phase2b-rejected@student.uiu.ac.bd', 'role', 'authenticated')::text, true);
  perform public.finalize_uiussc_registration(null);

  select application.id, application.volunteer_profile_id
  into v_rejected_application, v_rejected_profile
  from public.membership_applications application
  where application.auth_user_id = v_rejected_auth;

  perform set_config('request.jwt.claim.sub', v_super_auth::text, true);
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_super_auth::text, 'role', 'authenticated')::text, true);
  perform public.review_panel_member_registration(v_rejected_application, 'rejected', 'Phase 2B rejection acceptance');

  if exists (
    select 1 from public.volunteer_club_positions assignment
    where assignment.volunteer_profile_id = v_rejected_profile
  ) or exists (
    select 1 from public.volunteer_department_memberships membership
    where membership.volunteer_profile_id = v_rejected_profile
      and membership.membership_status = 'approved'
  ) or not exists (
    select 1 from public.volunteer_profiles profile
    where profile.id = v_rejected_profile
      and profile.account_status = 'rejected'
      and profile.onboarding_status = 'rejected'
  ) then
    raise exception 'Rejected Panel Member received access or incorrect profile state';
  end if;

  if not exists (
    select 1 from public.notifications notification
    where notification.recipient_profile_id = v_rejected_profile
      and notification.related_record_id = v_rejected_application
      and notification.category = 'APPROVAL'
  ) then
    raise exception 'Rejected Panel Member notification was not created';
  end if;
end;
$$;

rollback;
