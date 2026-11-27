-- Phase 5.3 event volunteer assignment acceptance. All fixtures roll back.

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
  v_department uuid;
  v_other_department uuid := gen_random_uuid();
  v_event uuid := gen_random_uuid();
  v_operation uuid := gen_random_uuid();
  v_attendance_event uuid := gen_random_uuid();
begin
  select id into v_department
  from public.club_departments
  where slug = 'volunteer-management' and status = 'active' and archived_at is null;

  if v_department is null then raise exception 'Volunteer Department is required'; end if;

  insert into public.club_departments (id, name, slug, status, display_order)
  values (v_other_department, 'Phase 5.3 Other Department', 'phase53-' || substr(v_suffix, 1, 12), 'active', 9999);

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values
    (v_head_auth, 'authenticated', 'authenticated', 'phase53-head-' || v_suffix || '@student.uiu.ac.bd', '+8801720000531', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_outsider_auth, 'authenticated', 'authenticated', 'phase53-other-' || v_suffix || '@student.uiu.ac.bd', '+8801720000532', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
    (v_member_auth, 'authenticated', 'authenticated', 'phase53-member-' || v_suffix || '@student.uiu.ac.bd', '+8801720000533', now(), now(), '{}'::jsonb, '{}'::jsonb, now(), now());

  insert into public.volunteer_profiles (
    id, auth_user_id, full_name, student_id, email, phone, academic_department,
    member_category, account_status, onboarding_status, joined_at
  ) values
    (v_head_profile, v_head_auth, 'Phase 5.3 Department Head', 'P53H-' || substr(v_suffix, 1, 10), 'phase53-head-' || v_suffix || '@student.uiu.ac.bd', '+8801720000531', 'CSE', 'panel_member', 'approved', 'approved', now()),
    (v_outsider_profile, v_outsider_auth, 'Phase 5.3 Other Executive', 'P53O-' || substr(v_suffix, 1, 10), 'phase53-other-' || v_suffix || '@student.uiu.ac.bd', '+8801720000532', 'CSE', 'panel_member', 'approved', 'approved', now()),
    (v_member_profile, v_member_auth, 'Phase 5.3 General Member', 'P53M-' || substr(v_suffix, 1, 10), 'phase53-member-' || v_suffix || '@student.uiu.ac.bd', '+8801720000533', 'CSE', 'general_member', 'approved', 'approved', now());

  insert into public.volunteer_department_memberships (
    volunteer_profile_id, department_id, department_role, membership_status,
    is_primary, requested_at, approved_at
  ) values
    (v_head_profile, v_department, 'department_head', 'approved', true, now(), now()),
    (v_outsider_profile, v_other_department, 'executive', 'approved', true, now(), now());

  insert into public.events (
    id, title, slug, summary, description, category, event_date, location, status
  ) values (
    v_event, 'Phase 5.3 Assignment Event', 'phase53-' || v_suffix,
    'Assignment lifecycle test', 'Assignment lifecycle test', 'Other', current_date + 7, 'UIU Campus', 'published'
  );

  insert into public.club_event_operations (id, event_id, operational_status, owner_profile_id, created_by)
  values (v_operation, v_event, 'published', v_head_profile, v_head_profile);

  insert into public.event_department_assignments (
    operation_id, event_id, department_id, assignment_title,
    responsibility_brief, assigned_by, assignment_status
  ) values (
    v_operation, v_event, v_department, 'Volunteer operations',
    'Manage event volunteer duties.', v_head_profile, 'in_progress'
  );

  insert into public.volunteer_department_attendance_events (
    id, department_id, event_id, title, event_date, event_kind, status
  ) values (
    v_attendance_event, v_department, v_event, 'Phase 5.3 Booth Duty', current_date + 7, 'booth', 'active'
  );

  perform set_config('phase53.head_auth', v_head_auth::text, true);
  perform set_config('phase53.outsider_auth', v_outsider_auth::text, true);
  perform set_config('phase53.member_auth', v_member_auth::text, true);
  perform set_config('phase53.member_profile', v_member_profile::text, true);
  perform set_config('phase53.department', v_department::text, true);
  perform set_config('phase53.event', v_event::text, true);
  perform set_config('phase53.attendance_event', v_attendance_event::text, true);
end;
$$;

select set_config('request.jwt.claim.sub', current_setting('phase53.head_auth'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('phase53.head_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare
  v_assignment uuid;
  v_duplicate_blocked boolean := false;
begin
  if not public.can_manage_event_volunteer_assignments(
    current_setting('phase53.event')::uuid,
    current_setting('phase53.department')::uuid
  ) then raise exception 'Authorized Department Head cannot manage assignments'; end if;

  select assignment_id into v_assignment
  from public.assign_event_volunteer(
    current_setting('phase53.event')::uuid,
    current_setting('phase53.department')::uuid,
    current_setting('phase53.member_profile')::uuid,
    'Booth coordinator', 'booth', 'UIU lobby',
    (current_date + 7 + time '10:00')::timestamptz,
    (current_date + 7 + time '12:00')::timestamptz
  );
  perform set_config('phase53.assignment', v_assignment::text, true);

  begin
    perform * from public.assign_event_volunteer(
      current_setting('phase53.event')::uuid,
      current_setting('phase53.department')::uuid,
      current_setting('phase53.member_profile')::uuid,
      'Booth coordinator', 'booth', 'UIU lobby',
      (current_date + 7 + time '10:00')::timestamptz,
      (current_date + 7 + time '12:00')::timestamptz
    );
  exception when unique_violation then v_duplicate_blocked := true;
  end;
  if not v_duplicate_blocked then raise exception 'Duplicate active duty was accepted'; end if;

  if (select count(*) from public.fetch_event_members(current_setting('phase53.attendance_event')::uuid, 'booth')
      where member_id = current_setting('phase53.member_profile')::uuid) <> 1 then
    raise exception 'Assigned booth volunteer is missing or duplicated in canonical attendance roster';
  end if;
end;
$$;

reset role;
select set_config('request.jwt.claim.sub', current_setting('phase53.outsider_auth'), true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('phase53.outsider_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
declare v_blocked boolean := false;
begin
  if public.can_manage_event_volunteer_assignments(current_setting('phase53.event')::uuid, current_setting('phase53.department')::uuid) then
    raise exception 'Other-department executive crossed assignment scope';
  end if;
  begin
    perform * from public.assign_event_volunteer(
      current_setting('phase53.event')::uuid, current_setting('phase53.department')::uuid,
      current_setting('phase53.member_profile')::uuid, 'Unauthorized duty'
    );
  exception when sqlstate '42501' then v_blocked := true;
  end;
  if not v_blocked then raise exception 'Unauthorized assignment was not denied'; end if;
end;
$$;

reset role;
select set_config('request.jwt.claim.sub', current_setting('phase53.member_auth'), true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('phase53.member_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
begin
  if (select count(*) from public.get_my_event_duties(false)
      where assignment_id = current_setting('phase53.assignment')::uuid) <> 1 then
    raise exception 'Assigned volunteer cannot see own duty';
  end if;
  if not exists (
    select 1 from public.notifications
    where recipient_profile_id = current_setting('phase53.member_profile')::uuid
      and related_record_id = current_setting('phase53.assignment')::uuid
      and message like 'You have been assigned for an event duty.%'
  ) then raise exception 'Assignment notification was not generated'; end if;
  perform * from public.change_event_volunteer_assignment_status(
    current_setting('phase53.assignment')::uuid, 'confirmed', null
  );
end;
$$;

reset role;
select set_config('request.jwt.claim.sub', current_setting('phase53.head_auth'), true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('phase53.head_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

select * from public.change_event_volunteer_assignment_status(
  current_setting('phase53.assignment')::uuid, 'cancelled', 'Duty plan changed'
);

do $$
begin
  if (select count(*) from public.fetch_event_members(current_setting('phase53.attendance_event')::uuid, 'booth')
      where member_id = current_setting('phase53.member_profile')::uuid) <> 0 then
    raise exception 'Cancelled duty remained in active booth roster';
  end if;
end;
$$;

reset role;
select set_config('request.jwt.claim.sub', current_setting('phase53.member_auth'), true);
select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('phase53.member_auth'), 'role', 'authenticated')::text, true);
set local role authenticated;

do $$
begin
  if exists (select 1 from public.get_my_event_duties(false) where assignment_id = current_setting('phase53.assignment')::uuid) then
    raise exception 'Cancelled duty remained in active volunteer view';
  end if;
  if not exists (select 1 from public.get_my_event_duties(true) where assignment_id = current_setting('phase53.assignment')::uuid) then
    raise exception 'Cancelled duty history was lost';
  end if;
end;
$$;

reset role;
rollback;
