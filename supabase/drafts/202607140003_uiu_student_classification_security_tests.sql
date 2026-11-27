-- Phase 3A.1 account classification acceptance. All fixtures are rolled back.

begin;

do $$
declare
  v_student_auth uuid := gen_random_uuid();
  v_general_auth uuid := gen_random_uuid();
  v_general_profile uuid;
  v_department_id uuid;
  v_count integer;
begin
  if public.is_registration_email_allowed('student@gmail.com')
    or public.is_registration_email_allowed('student@yahoo.com')
    or public.is_registration_email_allowed('student@hotmail.com') then
    raise exception 'External email domain was accepted';
  end if;

  if not public.is_registration_email_allowed('phase3a1@student.uiu.ac.bd') then
    raise exception 'Official UIU student domain was rejected';
  end if;

  begin
    insert into auth.users (
      id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) values (
      gen_random_uuid(), 'authenticated', 'authenticated',
      'phase3a1@gmail.com', '+8801710000100', now(), now(), '{}'::jsonb,
      jsonb_build_object(
        'uiussc_registration_version', '1',
        'full_name', 'External Account',
        'phone', '+8801710000100',
        'student_id', 'PHASE3A1-EXTERNAL',
        'academic_department', 'Computer Science and Engineering',
        'program', 'BSc in CSE',
        'batch', '261',
        'registration_type', 'ui_student',
        'prior_membership_status', 'not_club_member',
        'requested_position_id', '',
        'requested_department_id', ''
      ), now(), now()
    );
    raise exception 'External registration unexpectedly succeeded';
  exception
    when sqlstate '22023' then null;
  end;

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_student_auth, 'authenticated', 'authenticated',
    'phase3a1-student@student.uiu.ac.bd', '+8801710000101', now(), now(), '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 3A1 UIU Student',
      'phone', '+8801710000101',
      'student_id', 'PHASE3A1-STUDENT',
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'ui_student',
      'prior_membership_status', 'not_club_member',
      'requested_position_id', '',
      'requested_department_id', ''
    ), now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_student_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase3a1-student@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', v_student_auth::text,
    'email', 'phase3a1-student@student.uiu.ac.bd',
    'role', 'authenticated'
  )::text, true);

  perform public.finalize_uiussc_registration(null);

  if not exists (
    select 1 from public.membership_applications application
    where application.auth_user_id = v_student_auth
      and application.registration_type = 'ui_student'
      and application.status = 'approved'
      and application.email_verified_at is not null
      and application.phone_verified_at is not null
  ) then
    raise exception 'Verified UIU Student registration was not activated';
  end if;

  if exists (select 1 from public.volunteer_profiles where auth_user_id = v_student_auth)
    or public.current_volunteer_profile_id() is not null then
    raise exception 'UIU Student registration created a club volunteer profile';
  end if;

  select count(*) into v_count from public.get_current_effective_capabilities();
  if v_count <> 0 then
    raise exception 'UIU Student received operational capabilities';
  end if;

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_general_auth, 'authenticated', 'authenticated',
    'phase3a1-member@student.uiu.ac.bd', '+8801710000102', now(), now(), '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 3A1 General Member',
      'phone', '+8801710000102',
      'student_id', 'PHASE3A1-MEMBER',
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'general_member',
      'prior_membership_status', 'existing_club_member',
      'requested_position_id', '',
      'requested_department_id', ''
    ), now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_general_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase3a1-member@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', v_general_auth::text,
    'email', 'phase3a1-member@student.uiu.ac.bd',
    'role', 'authenticated'
  )::text, true);

  perform public.finalize_uiussc_registration(null);

  select profile.id into v_general_profile
  from public.volunteer_profiles profile
  where profile.auth_user_id = v_general_auth
    and profile.member_category = 'general_member'
    and profile.account_status = 'approved'
    and profile.onboarding_status = 'approved';

  if v_general_profile is null then
    raise exception 'General Member profile was not activated';
  end if;

  if exists (
    select 1 from public.volunteer_club_positions assignment
    where assignment.volunteer_profile_id = v_general_profile and assignment.status = 'active'
  ) or exists (
    select 1 from public.volunteer_department_memberships membership
    where membership.volunteer_profile_id = v_general_profile and membership.membership_status = 'approved'
  ) then
    raise exception 'General Member received operational assignment automatically';
  end if;

  select public.volunteer_department_id() into v_department_id;
  if v_department_id is not null and public.can_view_volunteer_department(v_department_id) then
    raise exception 'General Member can access Volunteer Department operations';
  end if;

  perform * from public.get_my_member_attendance_history(5);
  perform * from public.get_my_member_participation_history(5);
end;
$$;

rollback;
