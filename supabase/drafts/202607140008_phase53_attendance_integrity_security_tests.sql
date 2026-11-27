-- Phase 5.3.1 attendance integrity acceptance. All fixtures roll back.

begin;

do $$
declare
  v_suffix text := replace(gen_random_uuid()::text, '-', '');
  v_manager_auth uuid := gen_random_uuid();
  v_viewer_auth uuid := gen_random_uuid();
  v_general_auth uuid := gen_random_uuid();
  v_manager_profile uuid := gen_random_uuid();
  v_viewer_profile uuid := gen_random_uuid();
  v_general_profile uuid := gen_random_uuid();
  v_unassigned_profile uuid := gen_random_uuid();
  v_department uuid := gen_random_uuid();
  v_event uuid := gen_random_uuid();
  v_operation uuid := gen_random_uuid();
  v_booth_session uuid := gen_random_uuid();
  v_meeting_session uuid := gen_random_uuid();
  v_serial_count_before bigint;
begin
  insert into public.club_departments (id, name, slug, status, display_order)
  values (v_department, 'Phase 5.3.1 Scale Department', 'p531-' || substr(v_suffix, 1, 12), 'active', 9999);

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values
    (v_manager_auth, 'authenticated', 'authenticated', 'p531-head-' || v_suffix || '@student.uiu.ac.bd', '+8801731000001', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_viewer_auth, 'authenticated', 'authenticated', 'p531-view-' || v_suffix || '@student.uiu.ac.bd', '+8801731000002', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_general_auth, 'authenticated', 'authenticated', 'p531-member-' || v_suffix || '@student.uiu.ac.bd', '+8801731000003', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now());

  insert into public.volunteer_profiles (
    id, auth_user_id, full_name, student_id, email, phone, academic_department,
    member_category, account_status, onboarding_status, joined_at
  ) values
    (v_manager_profile, v_manager_auth, 'Phase 5.3.1 Head', 'P531H-' || substr(v_suffix, 1, 10), 'p531-head-' || v_suffix || '@student.uiu.ac.bd', '+8801731000001', 'CSE', 'panel_member', 'approved', 'approved', now()),
    (v_viewer_profile, v_viewer_auth, 'Phase 5.3.1 Viewer', 'P531V-' || substr(v_suffix, 1, 10), 'p531-view-' || v_suffix || '@student.uiu.ac.bd', '+8801731000002', 'EEE', 'panel_member', 'approved', 'approved', now()),
    (v_general_profile, v_general_auth, 'Phase 5.3.1 General', 'P531G-' || substr(v_suffix, 1, 10), 'p531-member-' || v_suffix || '@student.uiu.ac.bd', '+8801731000003', 'BBA', 'general_member', 'approved', 'approved', now()),
    (v_unassigned_profile, null, 'Phase 5.3.1 Unassigned', 'P531U-' || substr(v_suffix, 1, 10), 'p531-unassigned-' || v_suffix || '@student.uiu.ac.bd', '+8801731000004', 'CSE', 'general_member', 'approved', 'approved', now());

  insert into public.volunteer_department_memberships (
    volunteer_profile_id, department_id, department_role, membership_status,
    is_primary, requested_at, approved_at
  ) values
    (v_manager_profile, v_department, 'department_head', 'approved', true, now(), now()),
    (v_viewer_profile, v_department, 'deputy_head', 'approved', true, now(), now());

  create temporary table phase531_bulk_profiles(profile_id uuid primary key, sequence_number integer) on commit drop;
  insert into phase531_bulk_profiles
  select gen_random_uuid(), value from generate_series(1, 1200) value;

  insert into public.volunteer_profiles (
    id, full_name, student_id, email, phone, academic_department,
    member_category, account_status, onboarding_status, joined_at
  )
  select profile_id, 'Phase 5.3.1 Scale Member ' || sequence_number,
    'P531S-' || substr(v_suffix, 1, 6) || '-' || sequence_number,
    'p531-scale-' || sequence_number || '-' || v_suffix || '@student.uiu.ac.bd',
    '+88018' || lpad(sequence_number::text, 8, '0'),
    case when sequence_number % 2 = 0 then 'CSE' else 'EEE' end,
    'general_member', 'approved', 'approved', now()
  from phase531_bulk_profiles;

  alter table public.volunteer_department_memberships disable trigger allocate_attendance_serial_on_membership;
  insert into public.volunteer_department_memberships (
    volunteer_profile_id, department_id, department_role, membership_status,
    is_primary, requested_at, approved_at
  )
  select profile_id, v_department, 'executive', 'approved', false, now(), now()
  from phase531_bulk_profiles;
  alter table public.volunteer_department_memberships enable trigger allocate_attendance_serial_on_membership;
  perform * from public.backfill_attendance_member_serials();

  insert into public.events (id, title, slug, summary, description, category, event_date, location, status)
  values (v_event, 'Phase 5.3.1 Booth Event', 'p531-' || v_suffix, 'Booth event', 'Booth event', 'Other', current_date + 2, 'UIU Campus', 'published');
  insert into public.club_event_operations (id, event_id, operational_status, owner_profile_id, created_by)
  values (v_operation, v_event, 'published', v_manager_profile, v_manager_profile);
  insert into public.event_department_assignments (
    operation_id, event_id, department_id, assignment_title, responsibility_brief,
    assigned_by, assignment_status
  ) values (v_operation, v_event, v_department, 'Booth operations', 'Operate the event booth.', v_manager_profile, 'in_progress');

  insert into public.event_volunteer_assignments (
    event_id, department_id, volunteer_profile_id, duty_title, assignment_type,
    location, start_time, end_time, status, assigned_by
  ) values (
    v_event, v_department, v_general_profile, 'Booth support', 'booth', 'UIU Lobby',
    (current_date + 2 + time '10:00')::timestamptz,
    (current_date + 2 + time '12:00')::timestamptz, 'assigned', v_manager_profile
  );

  insert into public.volunteer_department_attendance_events (
    id, department_id, event_id, title, event_date, event_kind, status
  ) values (v_booth_session, v_department, v_event, 'Phase 5.3.1 Booth', current_date + 2, 'booth', 'active');
  insert into public.volunteer_department_attendance_events (
    id, department_id, title, event_date, event_kind, status
  ) values (v_meeting_session, v_department, 'Phase 5.3.1 Meeting', current_date, 'meeting', 'active');

  select count(*) into v_serial_count_before from public.volunteer_department_member_serials;

  perform set_config('p531.manager_auth', v_manager_auth::text, true);
  perform set_config('p531.viewer_auth', v_viewer_auth::text, true);
  perform set_config('p531.general_profile', v_general_profile::text, true);
  perform set_config('p531.unassigned_profile', v_unassigned_profile::text, true);
  perform set_config('p531.department', v_department::text, true);
  perform set_config('p531.booth_session', v_booth_session::text, true);
  perform set_config('p531.meeting_session', v_meeting_session::text, true);
  perform set_config('p531.serial_before', v_serial_count_before::text, true);
end;
$$;

select set_config('request.jwt.claim.sub', current_setting('p531.manager_auth'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('p531.manager_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare
  v_saved integer;
  v_total bigint;
begin
  if (select count(*) from public.fetch_attendance_roster(
      current_setting('p531.booth_session')::uuid, null, null, null, 1, 50
    ) where member_id = current_setting('p531.general_profile')::uuid) <> 1 then
    raise exception 'Assigned General Member is missing from booth roster';
  end if;
  if exists (
    select 1 from public.fetch_attendance_roster(
      current_setting('p531.booth_session')::uuid, null, null, null, 1, 50
    ) where member_id = current_setting('p531.unassigned_profile')::uuid
  ) then raise exception 'Unassigned member appeared in booth roster'; end if;

  select saved_count into v_saved from public.save_attendance(
    current_setting('p531.booth_session')::uuid,
    'booth',
    jsonb_build_array(jsonb_build_object(
      'memberId', current_setting('p531.general_profile'),
      'present', true,
      'absent', false,
      'remarks', 'Assigned booth duty'
    ))
  );
  if v_saved <> 1 then raise exception 'Assigned General Member booth attendance was not saved'; end if;

  select max(total_count) into v_total from public.fetch_attendance_roster(
    current_setting('p531.meeting_session')::uuid, null, null, null, 1, 1
  );
  if v_total <> 1202 then raise exception 'Meeting roster did not use approved department memberships'; end if;

  if (select count(*) from public.fetch_attendance_roster(
      current_setting('p531.meeting_session')::uuid, null, null, null, 13, 100
    )) <> 2 then
    raise exception 'Server pagination failed for a 1200+ member roster';
  end if;

  if (select count(*) from public.fetch_attendance_sessions('meeting') where event_kind <> 'meeting') <> 0
    or (select count(*) from public.fetch_attendance_sessions('booth') where event_kind <> 'booth' or source_event_id is null) <> 0 then
    raise exception 'Meeting and booth session sources are mixed';
  end if;

  perform * from public.fetch_attendance_roster(
    current_setting('p531.meeting_session')::uuid, null, null, null, 1, 50
  );
  if (select count(*) from public.volunteer_department_member_serials)::text
      <> current_setting('p531.serial_before') then
    raise exception 'Attendance roster read created serial records';
  end if;
end;
$$;

reset role;
select set_config('request.jwt.claim.sub', current_setting('p531.viewer_auth'), true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('p531.viewer_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare
  v_denied boolean := false;
  v_updated_at timestamptz;
begin
  if not public.can_manage_attendance_event(current_setting('p531.booth_session')::uuid)
    or public.can_correct_attendance_event(current_setting('p531.booth_session')::uuid) then
    raise exception 'Manage and correction permissions were not separated';
  end if;
  select updated_at into v_updated_at from public.volunteer_attendance_records
  where attendance_event_id = current_setting('p531.booth_session')::uuid
    and volunteer_profile_id = current_setting('p531.general_profile')::uuid;
  begin
    perform * from public.save_attendance(
      current_setting('p531.booth_session')::uuid, 'booth',
      jsonb_build_array(jsonb_build_object(
        'memberId', current_setting('p531.general_profile'),
        'present', false, 'absent', true,
        'expectedUpdatedAt', v_updated_at,
        'correctionReason', 'Unauthorized correction attempt'
      ))
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'User without correction permission changed saved attendance'; end if;
end;
$$;

reset role;
select set_config('request.jwt.claim.sub', (select auth_user_id::text from public.volunteer_profiles where id = current_setting('p531.general_profile')::uuid), true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('request.jwt.claim.sub'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare v_denied boolean := false;
begin
  begin
    perform * from public.save_attendance(
      current_setting('p531.meeting_session')::uuid, 'meeting',
      jsonb_build_array(jsonb_build_object(
        'memberId', current_setting('p531.general_profile'), 'present', true, 'absent', false
      ))
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Unauthorized member managed attendance'; end if;
end;
$$;

reset role;
rollback;
