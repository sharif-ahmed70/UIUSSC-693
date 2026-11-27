-- Phase 5.3.1 follow-up: assignment-backed booth sessions are provisioned
-- during the assignment lifecycle, never through attendance roster reads.

create or replace function public.allocate_attendance_serial_on_booth_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.events%rowtype;
begin
  if new.assignment_type = 'booth' and new.status <> 'cancelled' then
    perform public.ensure_volunteer_department_member_serial(
      new.department_id,
      new.volunteer_profile_id,
      new.assigned_by
    );

    select * into v_event from public.events where id = new.event_id;
    if found and not exists (
      select 1 from public.volunteer_department_attendance_events attendance_event
      where attendance_event.event_id = new.event_id
        and attendance_event.department_id = new.department_id
        and attendance_event.event_kind = 'booth'
        and attendance_event.archived_at is null
    ) then
      insert into public.volunteer_department_attendance_events (
        department_id, event_id, title, event_date, event_kind,
        location, status, created_by
      ) values (
        new.department_id, new.event_id, v_event.title || ' - Booth Duty',
        v_event.event_date, 'booth', coalesce(new.location, v_event.location),
        'active', new.assigned_by
      );
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.allocate_attendance_serial_on_booth_assignment()
from anon, authenticated, public;

-- Provision sessions for active booth assignments that predate this trigger.
insert into public.volunteer_department_attendance_events (
  department_id, event_id, title, event_date, event_kind,
  location, status, created_by
)
select assignment.department_id, assignment.event_id,
  event.title || ' - Booth Duty', event.event_date, 'booth',
  coalesce(min(assignment.location), event.location), 'active',
  (array_agg(assignment.assigned_by order by assignment.created_at))[1]
from public.event_volunteer_assignments assignment
join public.events event on event.id = assignment.event_id
where assignment.assignment_type = 'booth'
  and assignment.status <> 'cancelled'
  and not exists (
    select 1 from public.volunteer_department_attendance_events attendance_event
    where attendance_event.event_id = assignment.event_id
      and attendance_event.department_id = assignment.department_id
      and attendance_event.event_kind = 'booth'
      and attendance_event.archived_at is null
  )
group by assignment.department_id, assignment.event_id, event.title, event.event_date, event.location;

select public.write_club_audit_log(
  'attendance.phase53_booth_sessions_ready', 'attendance', null, null,
  jsonb_build_object('assignment_backed_sessions', true, 'read_side_effects', false)
);
