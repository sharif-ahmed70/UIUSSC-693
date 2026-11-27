-- Read-only Phase 5.1/5.2 deployment verification.

select
  (select count(*) from public.system_permissions
    where permission_key in ('attendance.view', 'attendance.manage', 'attendance.report', 'attendance.correct')
      and is_active = true) = 4 as attendance_permissions_ready,
  (select count(*) from public.volunteer_attendance where attendance_type = 'meeting') as legacy_meeting_rows,
  (select count(*) from public.volunteer_attendance_records where legacy_volunteer_attendance_id is not null) as canonical_meeting_rows,
  (select count(*) from public.volunteer_attendance where attendance_type = 'booth') as legacy_booth_rows,
  (select count(*) from public.volunteer_booth_attendance_records where legacy_volunteer_attendance_id is not null) as canonical_booth_rows,
  (select count(*)
    from public.volunteer_attendance legacy
    left join public.volunteer_attendance_records canonical
      on canonical.legacy_volunteer_attendance_id = legacy.id
    where legacy.attendance_type = 'meeting' and canonical.id is null) as missing_meeting_rows,
  (select count(*)
    from public.volunteer_attendance legacy
    left join public.volunteer_booth_attendance_records canonical
      on canonical.legacy_volunteer_attendance_id = legacy.id
    where legacy.attendance_type = 'booth' and canonical.id is null) as missing_booth_rows,
  (select count(*) from (
    select attendance_event_id, volunteer_profile_id
    from public.volunteer_attendance_records
    group by attendance_event_id, volunteer_profile_id
    having count(*) > 1
  ) duplicates) as duplicate_canonical_member_sessions;
