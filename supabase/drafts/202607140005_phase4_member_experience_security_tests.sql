-- Phase 4 General Member and verified Blood Support acceptance. All fixtures are rolled back.

begin;

do $$
declare
  v_member_auth uuid := gen_random_uuid();
  v_other_auth uuid := gen_random_uuid();
  v_member_profile uuid;
  v_other_profile uuid := gen_random_uuid();
  v_department uuid;
  v_attendance_event uuid := gen_random_uuid();
  v_public_event uuid := gen_random_uuid();
  v_suffix text := replace(gen_random_uuid()::text, '-', '');
begin
  select id into v_department
  from public.club_departments
  where status = 'active' and archived_at is null
  order by display_order, id
  limit 1;

  if v_department is null then
    raise exception 'An active department is required for the Phase 4 attendance fixture';
  end if;

  update public.blood_support_settings
  set setting_value = 'true'::jsonb, is_active = true
  where setting_key = 'public_request_intake_enabled';

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_member_auth, 'authenticated', 'authenticated',
    'phase4-' || v_suffix || '@student.uiu.ac.bd', '+8801710000301', now(), now(), '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 4 General Member',
      'phone', '+8801710000301',
      'student_id', 'PHASE4-' || upper(substr(v_suffix, 1, 10)),
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'general_member',
      'prior_membership_status', 'existing_club_member',
      'requested_position_id', '',
      'requested_department_id', ''
    ), now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_member_auth::text, true);
  perform set_config('request.jwt.claim.email', 'phase4-' || v_suffix || '@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', v_member_auth::text,
    'email', 'phase4-' || v_suffix || '@student.uiu.ac.bd',
    'role', 'authenticated'
  )::text, true);
  perform public.finalize_uiussc_registration(null);

  select id into v_member_profile
  from public.volunteer_profiles
  where auth_user_id = v_member_auth;

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_other_auth, 'authenticated', 'authenticated',
    'phase4-other-' || v_suffix || '@student.uiu.ac.bd', '+8801710000302', now(), now(),
    '{}'::jsonb, '{}'::jsonb, now(), now()
  );

  insert into public.volunteer_profiles (
    id, auth_user_id, full_name, student_id, email, phone, academic_department,
    account_status, onboarding_status, member_category, joined_at
  ) values (
    v_other_profile, v_other_auth, 'Other Phase 4 Member',
    'OTHER-' || upper(substr(v_suffix, 1, 10)),
    'phase4-other-' || v_suffix || '@student.uiu.ac.bd', '+8801710000302',
    'Computer Science and Engineering', 'approved', 'approved', 'general_member', now()
  );

  insert into public.volunteer_department_attendance_events (
    id, department_id, title, event_date, event_kind, status
  ) values (
    v_attendance_event, v_department, 'Phase 4 Member Activity', current_date - 1, 'event', 'completed'
  );

  insert into public.volunteer_attendance_records (
    attendance_event_id, department_id, volunteer_profile_id, attendance_status, recorded_at
  ) values
    (v_attendance_event, v_department, v_member_profile, 'present', now()),
    (v_attendance_event, v_department, v_other_profile, 'absent', now());

  insert into public.events (
    id, title, slug, summary, description, category, event_date, location,
    registration_open, status, published_at
  ) values (
    v_public_event, 'Phase 4 Public Event', 'phase4-' || v_suffix,
    'Phase 4 event', 'Phase 4 event', 'Other', current_date - 1, 'UIU Campus',
    true, 'published', now()
  );

  insert into public.event_registrations (
    event_id, full_name, student_id, email, phone, status
  ) values
    (v_public_event, 'Phase 4 General Member', 'PHASE4-' || upper(substr(v_suffix, 1, 10)),
      'phase4-' || v_suffix || '@student.uiu.ac.bd', '+8801710000301', 'attended'),
    (v_public_event, 'Other Phase 4 Member', 'OTHER-' || upper(substr(v_suffix, 1, 10)),
      'phase4-other-' || v_suffix || '@student.uiu.ac.bd', '+8801710000302', 'attended');

  insert into public.notifications (
    recipient_profile_id, title, message, category, priority
  ) values
    (v_member_profile, 'Own Phase 4 Update', 'Visible to the member only', 'EVENT', 'NORMAL'),
    (v_other_profile, 'Other Phase 4 Update', 'Must remain hidden', 'EVENT', 'NORMAL');

  perform set_config('phase4.auth_user', v_member_auth::text, true);
  perform set_config('phase4.profile', v_member_profile::text, true);
end;
$$;

set local role authenticated;

do $$
declare
  v_count integer;
  v_hour_blocked boolean := false;
  v_duplicate_blocked boolean := false;
begin
  select count(*) into v_count from public.get_my_member_attendance_history(100);
  if v_count <> 1 then
    raise exception 'General Member attendance history is not self-scoped: % rows', v_count;
  end if;

  if not exists (
    select 1 from public.get_my_member_attendance_history(100)
    where activity_name = 'Phase 4 Member Activity' and attendance_status = 'present'
  ) then
    raise exception 'General Member own attendance was not returned';
  end if;

  select count(*) into v_count from public.get_my_member_participation_history(100);
  if v_count <> 1 then
    raise exception 'General Member participation history is not self-scoped: % rows', v_count;
  end if;

  select count(*) into v_count from public.notifications;
  if v_count <> 1 or not exists (select 1 from public.notifications where title = 'Own Phase 4 Update') then
    raise exception 'General Member notifications are not self-scoped';
  end if;

  if public.can_view_blood_operations()
    or public.can_manage_blood_requests()
    or public.can_manage_blood_donors()
    or public.can_manage_blood_matches() then
    raise exception 'General Member received Blood Support operational access';
  end if;

  perform * from public.submit_public_blood_request(
    '', '', '', 'A+', 1, now() + interval '1 day',
    'Phase 4 Hospital One', 'Badda', 'Dhaka', 'urgent', 'PHASE4-ONE', 'Friend'
  );

  begin
    perform * from public.submit_public_blood_request(
      '', '', '', 'A+', 1, now() + interval '1 day',
      'Phase 4 Hospital One', 'Badda', 'Dhaka', 'urgent', 'PHASE4-ONE', 'Friend'
    );
  exception when sqlstate 'P0001' then
    v_duplicate_blocked := true;
  end;
  if not v_duplicate_blocked then
    raise exception 'Duplicate active blood request was accepted';
  end if;

  begin
    perform * from public.submit_public_blood_request(
      '', '', '', 'B+', 1, now() + interval '2 days',
      'Phase 4 Hospital Two', 'Badda', 'Dhaka', 'normal', 'PHASE4-TWO', 'Relative'
    );
  exception when sqlstate 'P0001' then
    v_hour_blocked := true;
  end;
  if not v_hour_blocked then
    raise exception 'Second blood request within one hour was accepted';
  end if;
end;
$$;

reset role;

update public.blood_requests
set created_at = now() - interval '2 hours'
where requester_auth_user_id = current_setting('phase4.auth_user')::uuid;

set local role authenticated;

do $$
begin
  perform * from public.submit_public_blood_request(
    '', '', '', 'B+', 1, now() + interval '2 days',
    'Phase 4 Hospital Two', 'Badda', 'Dhaka', 'normal', 'PHASE4-TWO', 'Relative'
  );
end;
$$;

reset role;

update public.blood_requests
set created_at = now() - interval '2 hours'
where requester_auth_user_id = current_setting('phase4.auth_user')::uuid;

set local role authenticated;

do $$
declare
  v_day_blocked boolean := false;
begin
  begin
    perform * from public.submit_public_blood_request(
      '', '', '', 'O+', 1, now() + interval '3 days',
      'Phase 4 Hospital Three', 'Badda', 'Dhaka', 'normal', 'PHASE4-THREE', 'Relative'
    );
  exception when sqlstate 'P0001' then
    v_day_blocked := true;
  end;
  if not v_day_blocked then
    raise exception 'Third blood request within 24 hours was accepted';
  end if;

  if exists (select 1 from public.blood_donor_profiles)
    or exists (select 1 from public.blood_matches)
    or exists (select 1 from public.blood_requests) then
    raise exception 'General Member can read Blood Support operational data';
  end if;
end;
$$;

rollback;
