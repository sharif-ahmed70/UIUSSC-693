-- Phase 5.1/5.2 attendance consolidation acceptance. All fixtures roll back.

begin;

do $$
declare
  v_suffix text := replace(gen_random_uuid()::text, '-', '');
  v_head_auth uuid := gen_random_uuid();
  v_outsider_auth uuid := gen_random_uuid();
  v_member_auth uuid := gen_random_uuid();
  v_head_profile uuid := gen_random_uuid();
  v_outsider_profile uuid := gen_random_uuid();
  v_member_profile uuid := gen_random_uuid();
  v_volunteer_department uuid;
  v_other_department uuid := gen_random_uuid();
  v_canonical_event uuid := gen_random_uuid();
  v_legacy_event uuid := gen_random_uuid();
  v_legacy_meeting uuid := gen_random_uuid();
  v_legacy_booth uuid := gen_random_uuid();
begin
  select id into v_volunteer_department
  from public.club_departments
  where slug = 'volunteer-management'
    and status = 'active'
    and archived_at is null;

  if v_volunteer_department is null then
    raise exception 'Volunteer Department is required for Phase 5 tests';
  end if;

  insert into public.club_departments (id, name, slug, status, display_order)
  values (v_other_department, 'Phase 5 Other Department', 'phase5-' || substr(v_suffix, 1, 12), 'active', 9999);

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values
    (v_head_auth, 'authenticated', 'authenticated', 'phase5-head-' || v_suffix || '@student.uiu.ac.bd', '+8801720000401', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_outsider_auth, 'authenticated', 'authenticated', 'phase5-other-' || v_suffix || '@student.uiu.ac.bd', '+8801720000402', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_member_auth, 'authenticated', 'authenticated', 'phase5-member-' || v_suffix || '@student.uiu.ac.bd', '+8801720000403', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now());

  insert into public.volunteer_profiles (
    id, auth_user_id, full_name, student_id, email, phone, academic_department,
    account_status, onboarding_status, joined_at
  ) values
    (v_head_profile, v_head_auth, 'Phase 5 Volunteer Head', 'P5H-' || substr(v_suffix, 1, 10), 'phase5-head-' || v_suffix || '@student.uiu.ac.bd', '+8801720000401', 'CSE', 'approved', 'approved', now()),
    (v_outsider_profile, v_outsider_auth, 'Phase 5 Other Executive', 'P5O-' || substr(v_suffix, 1, 10), 'phase5-other-' || v_suffix || '@student.uiu.ac.bd', '+8801720000402', 'CSE', 'approved', 'approved', now()),
    (v_member_profile, v_member_auth, 'Phase 5 Member', 'P5M-' || substr(v_suffix, 1, 10), 'phase5-member-' || v_suffix || '@student.uiu.ac.bd', '+8801720000403', 'CSE', 'approved', 'approved', now());

  insert into public.volunteer_department_memberships (
    volunteer_profile_id, department_id, department_role, membership_status,
    is_primary, requested_at, approved_at
  ) values
    (v_head_profile, v_volunteer_department, 'department_head', 'approved', true, now(), now()),
    (v_member_profile, v_volunteer_department, 'executive', 'approved', true, now(), now()),
    (v_outsider_profile, v_other_department, 'executive', 'approved', true, now(), now());

  insert into public.volunteer_department_attendance_events (
    id, department_id, title, event_date, event_kind, status
  ) values (
    v_canonical_event, v_volunteer_department, 'Phase 5 Canonical Meeting', current_date, 'meeting', 'active'
  );

  insert into public.volunteer_events (
    id, department_id, name, event_date, location, status, created_by,
    created_at, updated_at
  ) values (
    v_legacy_event, v_volunteer_department, 'Phase 5 Legacy Attendance',
    current_date - 1, 'UIU Campus', 'completed', v_head_profile,
    now() - interval '2 days', now() - interval '1 day'
  );

  insert into public.volunteer_attendance (
    id, serial, member_id, event_id, attendance_type, time_slot, present,
    remarks, recorded_by, recorded_at, created_at, updated_at
  ) values
    (v_legacy_meeting, 1, v_member_profile, v_legacy_event, 'meeting', null, true,
      'Legacy meeting', v_head_profile, now() - interval '1 day', now() - interval '2 days', now() - interval '1 day'),
    (v_legacy_booth, 1, v_member_profile, v_legacy_event, 'booth',
      tsrange((current_date - 1 + time '10:00')::timestamp, (current_date - 1 + time '12:00')::timestamp, '[)'),
      false, 'Legacy booth', v_head_profile, now() - interval '1 day', now() - interval '2 days', now() - interval '1 day');

  perform * from public.backfill_legacy_volunteer_attendance();

  if not exists (
    select 1 from public.volunteer_attendance_records
    where legacy_volunteer_attendance_id = v_legacy_meeting
      and volunteer_profile_id = v_member_profile
      and attendance_status = 'present'
      and recorded_by = v_head_profile
      and created_at = now() - interval '2 days'
  ) then
    raise exception 'Legacy meeting attendance was not preserved';
  end if;

  if not exists (
    select 1 from public.volunteer_booth_attendance_records
    where legacy_volunteer_attendance_id = v_legacy_booth
      and attendance_status = 'absent'
      and recorded_by = v_head_profile
      and created_at = now() - interval '2 days'
  ) then
    raise exception 'Legacy booth attendance was not preserved';
  end if;

  perform * from public.backfill_legacy_volunteer_attendance();

  if (select count(*) from public.volunteer_attendance_records where legacy_volunteer_attendance_id = v_legacy_meeting) <> 1
    or (select count(*) from public.volunteer_booth_attendance_records where legacy_volunteer_attendance_id = v_legacy_booth) <> 1 then
    raise exception 'Legacy backfill is not idempotent';
  end if;

  if (select count(*) from public.volunteer_attendance where attendance_type = 'meeting')
      <> (select count(*) from public.volunteer_attendance_records where legacy_volunteer_attendance_id is not null)
    or (select count(*) from public.volunteer_attendance where attendance_type = 'booth')
      <> (select count(*) from public.volunteer_booth_attendance_records where legacy_volunteer_attendance_id is not null) then
    raise exception 'Legacy and canonical attendance counts do not match';
  end if;

  perform set_config('phase5.head_auth', v_head_auth::text, true);
  perform set_config('phase5.outsider_auth', v_outsider_auth::text, true);
  perform set_config('phase5.member_auth', v_member_auth::text, true);
  perform set_config('phase5.member_profile', v_member_profile::text, true);
  perform set_config('phase5.department', v_volunteer_department::text, true);
  perform set_config('phase5.event', v_canonical_event::text, true);
end;
$$;

select set_config('request.jwt.claim.sub', current_setting('phase5.head_auth'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', current_setting('phase5.head_auth'), 'role', 'authenticated'
)::text, true);

set local role authenticated;

do $$
declare
  v_saved integer;
  v_updated_at timestamptz;
begin
  if not public.can_manage_attendance_department(current_setting('phase5.department')::uuid)
    or not public.can_correct_attendance_department(current_setting('phase5.department')::uuid) then
    raise exception 'Volunteer Department Head did not receive attendance capabilities';
  end if;

  select saved_count into v_saved
  from public.save_attendance(
    current_setting('phase5.event')::uuid,
    'meeting',
    jsonb_build_array(jsonb_build_object(
      'memberId', current_setting('phase5.member_profile'),
      'present', true,
      'absent', false,
      'remarks', 'Initial mark'
    ))
  );

  if v_saved <> 1 then
    raise exception 'Authorized attendance save failed';
  end if;

  select updated_at into v_updated_at
  from public.volunteer_attendance_records
  where attendance_event_id = current_setting('phase5.event')::uuid
    and volunteer_profile_id = current_setting('phase5.member_profile')::uuid;

  perform * from public.save_attendance(
    current_setting('phase5.event')::uuid,
    'meeting',
    jsonb_build_array(jsonb_build_object(
      'memberId', current_setting('phase5.member_profile'),
      'present', false,
      'absent', true,
      'remarks', 'Authorized correction',
      'expectedUpdatedAt', v_updated_at,
      'correctionReason', 'Phase 5 correction permission verification'
    ))
  );
end;
$$;

reset role;

select set_config('request.jwt.claim.sub', current_setting('phase5.outsider_auth'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', current_setting('phase5.outsider_auth'), 'role', 'authenticated'
)::text, true);

set local role authenticated;

do $$
declare
  v_read_blocked boolean := false;
  v_write_blocked boolean := false;
begin
  if public.can_view_attendance_department(current_setting('phase5.department')::uuid)
    or public.can_manage_attendance_department(current_setting('phase5.department')::uuid) then
    raise exception 'Other-department executive crossed the attendance boundary';
  end if;

  begin
    perform * from public.fetch_event_members(current_setting('phase5.event')::uuid, 'meeting');
  exception when sqlstate '42501' then
    v_read_blocked := true;
  end;

  begin
    perform * from public.save_attendance(
      current_setting('phase5.event')::uuid,
      'meeting',
      jsonb_build_array(jsonb_build_object(
        'memberId', current_setting('phase5.member_profile'),
        'present', true,
        'absent', false
      ))
    );
  exception when sqlstate '42501' then
    v_write_blocked := true;
  end;

  if not v_read_blocked or not v_write_blocked then
    raise exception 'Unauthorized attendance access was not denied';
  end if;
end;
$$;

reset role;

do $$
declare
  v_duplicate_blocked boolean := false;
begin
  begin
    insert into public.volunteer_attendance_records (
      attendance_event_id, department_id, volunteer_profile_id, attendance_status
    ) values (
      current_setting('phase5.event')::uuid,
      current_setting('phase5.department')::uuid,
      current_setting('phase5.member_profile')::uuid,
      'present'
    );
  exception when unique_violation then
    v_duplicate_blocked := true;
  end;

  if not v_duplicate_blocked then
    raise exception 'Duplicate canonical attendance record was accepted';
  end if;
end;
$$;

select set_config('request.jwt.claim.sub', current_setting('phase5.member_auth'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', current_setting('phase5.member_auth'), 'role', 'authenticated'
)::text, true);

set local role authenticated;

do $$
begin
  if (select count(*) from public.get_my_member_attendance_history(100)
      where activity_name = 'Phase 5 Legacy Attendance' and attendance_type = 'meeting') <> 1 then
    raise exception 'Member history is not using one canonical attendance source';
  end if;
end;
$$;

rollback;
