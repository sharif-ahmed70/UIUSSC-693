-- Phase 5.3: event volunteer assignment lifecycle.
-- Event registrations remain expressions of interest and task assignees remain task-specific.

insert into public.system_permissions (
  permission_key, module_key, name, description, risk_level,
  supports_global_scope, supports_department_scope, supports_event_scope, supports_record_scope
)
values (
  'event.assignment.manage', 'event', 'Manage event volunteer assignments',
  'Assign volunteers to operational event duties within an authorized scope.',
  'elevated', true, true, true, true
)
on conflict (permission_key) do update set
  module_key = excluded.module_key,
  name = excluded.name,
  description = excluded.description,
  risk_level = excluded.risk_level,
  supports_global_scope = excluded.supports_global_scope,
  supports_department_scope = excluded.supports_department_scope,
  supports_event_scope = excluded.supports_event_scope,
  supports_record_scope = excluded.supports_record_scope,
  is_active = true;

insert into public.club_position_permission_policies (
  club_position_slug, permission_id, effect, scope_rule
)
select policy.position_slug, permission.id, 'allow', policy.scope_rule
from (values
  ('president', 'global'),
  ('vice-president', 'global'),
  ('general-secretary', 'global'),
  ('assistant-vice-president', 'assigned_event')
) as policy(position_slug, scope_rule)
join public.system_permissions permission
  on permission.permission_key = 'event.assignment.manage'
on conflict do nothing;

insert into public.department_role_permission_policies (
  department_role, permission_id, effect, scope_rule
)
select policy.department_role, permission.id, 'allow', 'own_department'
from (values ('department_head'), ('deputy_head')) as policy(department_role)
join public.system_permissions permission
  on permission.permission_key = 'event.assignment.manage'
on conflict do nothing;

create table if not exists public.event_volunteer_assignments (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete restrict,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  volunteer_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  duty_title text not null,
  assignment_type text not null default 'general',
  location text,
  start_time timestamptz,
  end_time timestamptz,
  status text not null default 'assigned',
  assigned_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  confirmed_at timestamptz,
  completed_at timestamptz,
  cancelled_by uuid references public.volunteer_profiles(id) on delete set null,
  cancelled_at timestamptz,
  cancellation_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint event_volunteer_assignments_duty_check check (length(btrim(duty_title)) between 2 and 160),
  constraint event_volunteer_assignments_type_check check (assignment_type ~ '^[a-z][a-z0-9_]{1,39}$'),
  constraint event_volunteer_assignments_status_check check (status in ('assigned', 'confirmed', 'completed', 'cancelled')),
  constraint event_volunteer_assignments_time_check check (
    (start_time is null and end_time is null)
    or (start_time is not null and end_time is not null and end_time > start_time)
  ),
  constraint event_volunteer_assignments_cancel_check check (
    status <> 'cancelled'
    or (
      cancelled_at is not null
      and cancelled_by is not null
      and nullif(btrim(coalesce(cancellation_reason, '')), '') is not null
    )
  )
);

create index if not exists event_volunteer_assignments_event_department_idx
on public.event_volunteer_assignments (event_id, department_id, status);

create index if not exists event_volunteer_assignments_profile_time_idx
on public.event_volunteer_assignments (volunteer_profile_id, start_time desc, created_at desc);

create unique index if not exists event_volunteer_assignments_active_duty_idx
on public.event_volunteer_assignments (
  event_id,
  department_id,
  volunteer_profile_id,
  lower(btrim(duty_title)),
  coalesce(start_time, '-infinity'::timestamptz),
  coalesce(end_time, 'infinity'::timestamptz)
)
where status <> 'cancelled';

drop trigger if exists set_event_volunteer_assignments_updated_at
on public.event_volunteer_assignments;
create trigger set_event_volunteer_assignments_updated_at
before update on public.event_volunteer_assignments
for each row execute function public.set_updated_at();

create or replace function public.can_manage_event_volunteer_assignments(
  p_event_id uuid,
  p_department_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.is_active_approved_volunteer()
    and (
      public.has_effective_permission('event.assignment.manage', 'global', null)
      or public.has_effective_permission('event.assignment.manage', 'event', p_event_id)
      or public.has_effective_permission('event.assignment.manage', 'department', p_department_id)
    );
$$;

create or replace function public.assign_event_volunteer(
  p_event_id uuid,
  p_department_id uuid,
  p_volunteer_profile_id uuid,
  p_duty_title text,
  p_assignment_type text default 'general',
  p_location text default null,
  p_start_time timestamptz default null,
  p_end_time timestamptz default null
)
returns table(assignment_id uuid, assignment_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_event public.events%rowtype;
  v_department public.club_departments%rowtype;
  v_profile public.volunteer_profiles%rowtype;
  v_assignment public.event_volunteer_assignments%rowtype;
  v_time_label text;
begin
  if v_actor is null or not public.can_manage_event_volunteer_assignments(p_event_id, p_department_id) then
    raise exception 'Not authorized to assign event volunteers' using errcode = '42501';
  end if;

  select * into v_event from public.events
  where id = p_event_id and status not in ('cancelled', 'archived')
  for update;
  if not found then
    raise exception 'Event is not available for volunteer assignment' using errcode = '22023';
  end if;

  select * into v_department from public.club_departments
  where id = p_department_id and status = 'active' and archived_at is null;
  if not found then
    raise exception 'Department must be active' using errcode = '22023';
  end if;

  if not exists (
    select 1 from public.event_department_assignments assignment
    where assignment.event_id = p_event_id
      and assignment.department_id = p_department_id
      and assignment.assignment_status <> 'cancelled'
  ) then
    raise exception 'Department is not assigned to this event' using errcode = '22023';
  end if;

  select * into v_profile from public.volunteer_profiles
  where id = p_volunteer_profile_id
    and account_status = 'approved'
    and onboarding_status = 'approved'
    and archived_at is null;
  if not found then
    raise exception 'Volunteer profile must be active and approved' using errcode = '22023';
  end if;

  if (p_start_time is null) <> (p_end_time is null)
    or (p_start_time is not null and p_end_time <= p_start_time) then
    raise exception 'Duty start and end time are invalid' using errcode = '22023';
  end if;

  insert into public.event_volunteer_assignments (
    event_id, department_id, volunteer_profile_id, duty_title, assignment_type,
    location, start_time, end_time, status, assigned_by
  ) values (
    p_event_id, p_department_id, p_volunteer_profile_id, btrim(p_duty_title),
    lower(btrim(coalesce(nullif(p_assignment_type, ''), 'general'))),
    nullif(btrim(coalesce(p_location, '')), ''), p_start_time, p_end_time,
    'assigned', v_actor
  ) returning * into v_assignment;

  v_time_label := case when p_start_time is null then '' else
    format(' from %s to %s', to_char(p_start_time, 'DD Mon YYYY HH24:MI'), to_char(p_end_time, 'DD Mon YYYY HH24:MI'))
  end;

  perform public.send_notification(
    p_volunteer_profile_id,
    'Event Duty Assigned',
    format('You have been assigned for an event duty. %s: %s%s.', v_event.title, v_assignment.duty_title, v_time_label),
    'EVENT',
    'HIGH',
    'event_volunteer_assignment',
    v_assignment.id,
    '/notifications'
  );

  perform public.write_club_audit_log(
    'EVENT_VOLUNTEER_ASSIGNED',
    'event_volunteer_assignment',
    v_assignment.id,
    p_department_id,
    jsonb_build_object(
      'event_id', p_event_id,
      'volunteer_profile_id', p_volunteer_profile_id,
      'duty_title', v_assignment.duty_title,
      'assignment_type', v_assignment.assignment_type,
      'start_time', p_start_time,
      'end_time', p_end_time
    )
  );

  return query select v_assignment.id, v_assignment.status;
exception when unique_violation then
  raise exception 'An active matching event duty already exists' using errcode = '23505';
end;
$$;

create or replace function public.change_event_volunteer_assignment_status(
  p_assignment_id uuid,
  p_status text,
  p_reason text default null
)
returns table(assignment_id uuid, assignment_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.event_volunteer_assignments%rowtype;
  v_previous_status text;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if p_status not in ('confirmed', 'completed', 'cancelled') then
    raise exception 'Unsupported assignment status' using errcode = '22023';
  end if;

  select * into v_assignment
  from public.event_volunteer_assignments
  where id = p_assignment_id
  for update;
  if not found then
    raise exception 'Event volunteer assignment not found' using errcode = 'P0002';
  end if;

  if v_assignment.status in ('completed', 'cancelled') then
    raise exception 'Closed event duty cannot be changed' using errcode = '22023';
  end if;

  if p_status = 'confirmed' then
    if v_actor <> v_assignment.volunteer_profile_id
      and not public.can_manage_event_volunteer_assignments(v_assignment.event_id, v_assignment.department_id) then
      raise exception 'Not authorized to confirm this duty' using errcode = '42501';
    end if;
  elsif not public.can_manage_event_volunteer_assignments(v_assignment.event_id, v_assignment.department_id) then
    raise exception 'Not authorized to close this duty' using errcode = '42501';
  end if;

  if p_status = 'cancelled' and v_reason is null then
    raise exception 'Cancellation reason is required' using errcode = '22023';
  end if;

  v_previous_status := v_assignment.status;
  update public.event_volunteer_assignments
  set status = p_status,
      confirmed_at = case when p_status = 'confirmed' then now() else confirmed_at end,
      completed_at = case when p_status = 'completed' then now() else completed_at end,
      cancelled_by = case when p_status = 'cancelled' then v_actor else cancelled_by end,
      cancelled_at = case when p_status = 'cancelled' then now() else cancelled_at end,
      cancellation_reason = case when p_status = 'cancelled' then v_reason else cancellation_reason end
  where id = p_assignment_id
  returning * into v_assignment;

  if p_status = 'cancelled' then
    perform public.send_notification(
      v_assignment.volunteer_profile_id,
      'Event Duty Cancelled',
      format('Your event duty %s has been cancelled. %s', v_assignment.duty_title, v_reason),
      'EVENT', 'NORMAL', 'event_volunteer_assignment', v_assignment.id, '/notifications'
    );
  end if;

  perform public.write_club_audit_log(
    'EVENT_VOLUNTEER_' || upper(p_status),
    'event_volunteer_assignment',
    v_assignment.id,
    v_assignment.department_id,
    jsonb_build_object(
      'event_id', v_assignment.event_id,
      'volunteer_profile_id', v_assignment.volunteer_profile_id,
      'previous_status', v_previous_status,
      'new_status', p_status,
      'reason', v_reason
    )
  );

  return query select v_assignment.id, v_assignment.status;
end;
$$;

create or replace function public.get_my_event_duties(p_include_cancelled boolean default false)
returns table(
  assignment_id uuid,
  event_id uuid,
  event_name text,
  event_date date,
  department_id uuid,
  department_name text,
  duty_title text,
  assignment_type text,
  location text,
  start_time timestamptz,
  end_time timestamptz,
  assignment_status text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    assignment.id,
    assignment.event_id,
    event.title,
    event.event_date,
    assignment.department_id,
    department.name,
    assignment.duty_title,
    assignment.assignment_type,
    assignment.location,
    assignment.start_time,
    assignment.end_time,
    assignment.status,
    assignment.created_at
  from public.event_volunteer_assignments assignment
  join public.events event on event.id = assignment.event_id
  join public.club_departments department on department.id = assignment.department_id
  where assignment.volunteer_profile_id = public.current_volunteer_profile_id()
    and (coalesce(p_include_cancelled, false) or assignment.status <> 'cancelled')
  order by coalesce(assignment.start_time, event.event_date::timestamptz) desc, assignment.created_at desc;
$$;

create or replace function public.get_manageable_event_duty_scopes()
returns table(
  event_id uuid,
  event_name text,
  event_date date,
  department_id uuid,
  department_name text
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    assignment.event_id,
    event.title,
    event.event_date,
    assignment.department_id,
    department.name
  from public.event_department_assignments assignment
  join public.events event on event.id = assignment.event_id
  join public.club_departments department on department.id = assignment.department_id
  where assignment.assignment_status <> 'cancelled'
    and event.status not in ('cancelled', 'archived')
    and public.can_manage_event_volunteer_assignments(assignment.event_id, assignment.department_id)
  order by event.event_date desc, event.title, department.name;
$$;

create or replace function public.get_event_duty_candidates(
  p_event_id uuid,
  p_department_id uuid
)
returns table(profile_id uuid, full_name text, student_id text, member_category text)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.can_manage_event_volunteer_assignments(p_event_id, p_department_id) then
    raise exception 'Not authorized to view assignment candidates' using errcode = '42501';
  end if;

  return query
  select profile.id, profile.full_name, profile.student_id, profile.member_category
  from public.volunteer_profiles profile
  where profile.account_status = 'approved'
    and profile.onboarding_status = 'approved'
    and profile.archived_at is null
  order by profile.full_name, profile.student_id;
end;
$$;

create or replace function public.get_managed_event_duties(
  p_event_id uuid,
  p_department_id uuid,
  p_include_cancelled boolean default false
)
returns table(
  assignment_id uuid,
  event_id uuid,
  event_name text,
  event_date date,
  department_id uuid,
  department_name text,
  volunteer_profile_id uuid,
  volunteer_name text,
  student_id text,
  duty_title text,
  assignment_type text,
  location text,
  start_time timestamptz,
  end_time timestamptz,
  assignment_status text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.can_manage_event_volunteer_assignments(p_event_id, p_department_id) then
    raise exception 'Not authorized to view managed event duties' using errcode = '42501';
  end if;

  return query
  select
    assignment.id, assignment.event_id, event.title, event.event_date,
    assignment.department_id, department.name,
    assignment.volunteer_profile_id, profile.full_name, profile.student_id,
    assignment.duty_title, assignment.assignment_type, assignment.location,
    assignment.start_time, assignment.end_time, assignment.status, assignment.created_at
  from public.event_volunteer_assignments assignment
  join public.events event on event.id = assignment.event_id
  join public.club_departments department on department.id = assignment.department_id
  join public.volunteer_profiles profile on profile.id = assignment.volunteer_profile_id
  where assignment.event_id = p_event_id
    and assignment.department_id = p_department_id
    and (coalesce(p_include_cancelled, false) or assignment.status <> 'cancelled')
  order by assignment.start_time nulls last, profile.full_name, assignment.created_at;
end;
$$;

alter table public.event_volunteer_assignments enable row level security;
revoke all on table public.event_volunteer_assignments from anon, authenticated;
grant select on table public.event_volunteer_assignments to authenticated;

create policy "Volunteers can read own event duties"
on public.event_volunteer_assignments for select to authenticated
using (volunteer_profile_id = public.current_volunteer_profile_id());

create policy "Managers can read scoped event duties"
on public.event_volunteer_assignments for select to authenticated
using (public.can_manage_event_volunteer_assignments(event_id, department_id));

revoke all on function public.can_manage_event_volunteer_assignments(uuid, uuid) from anon, public;
revoke all on function public.assign_event_volunteer(uuid, uuid, uuid, text, text, text, timestamptz, timestamptz) from anon, public;
revoke all on function public.change_event_volunteer_assignment_status(uuid, text, text) from anon, public;
revoke all on function public.get_my_event_duties(boolean) from anon, public;
revoke all on function public.get_manageable_event_duty_scopes() from anon, public;
revoke all on function public.get_event_duty_candidates(uuid, uuid) from anon, public;
revoke all on function public.get_managed_event_duties(uuid, uuid, boolean) from anon, public;

grant execute on function public.can_manage_event_volunteer_assignments(uuid, uuid) to authenticated;
grant execute on function public.assign_event_volunteer(uuid, uuid, uuid, text, text, text, timestamptz, timestamptz) to authenticated;
grant execute on function public.change_event_volunteer_assignment_status(uuid, text, text) to authenticated;
grant execute on function public.get_my_event_duties(boolean) to authenticated;
grant execute on function public.get_manageable_event_duty_scopes() to authenticated;
grant execute on function public.get_event_duty_candidates(uuid, uuid) to authenticated;
grant execute on function public.get_managed_event_duties(uuid, uuid, boolean) to authenticated;

-- Booth sessions linked to public events now use operational duty assignments
-- as their roster. Internal booth sessions retain department-roster compatibility.
create or replace function public.fetch_event_members(event_id uuid, attendance_type text)
returns table(
  serial integer,
  member_id uuid,
  picture text,
  full_name text,
  student_id text,
  member_type text,
  present boolean,
  absent boolean,
  remarks text,
  time_slot tsrange,
  updated_at timestamptz
)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.volunteer_department_attendance_events%rowtype;
  v_type text := coalesce(nullif(attendance_type, ''), 'meeting');
begin
  if v_type not in ('meeting', 'booth') then
    raise exception 'Invalid attendance type' using errcode = '22023';
  end if;

  select * into v_event
  from public.volunteer_department_attendance_events
  where id = fetch_event_members.event_id and archived_at is null;
  if not found then
    raise exception 'Attendance event not found' using errcode = 'P0002';
  end if;
  if not public.can_view_attendance_event(v_event.id) then
    raise exception 'Not authorized to view attendance' using errcode = '42501';
  end if;
  if v_event.event_kind <> v_type then
    raise exception 'Attendance type does not match the selected session' using errcode = '22023';
  end if;

  return query
  with department_members as (
    select
      profile.id,
      profile.profile_photo_path,
      profile.full_name,
      profile.student_id,
      case when profile.member_category = 'panel_member' then 'Panel' else 'General' end as member_type,
      null::timestamptz as duty_start,
      null::timestamptz as duty_end
    from public.volunteer_department_memberships membership
    join public.volunteer_profiles profile on profile.id = membership.volunteer_profile_id
    where membership.department_id = v_event.department_id
      and membership.membership_status = 'approved'
      and profile.account_status = 'approved'
      and profile.archived_at is null
      and (v_type <> 'booth' or v_event.event_id is null)
  ),
  booth_members as (
    select distinct on (profile.id)
      profile.id,
      profile.profile_photo_path,
      profile.full_name,
      profile.student_id,
      case when profile.member_category = 'panel_member' then 'Panel' else 'General' end,
      assignment.start_time,
      assignment.end_time
    from public.event_volunteer_assignments assignment
    join public.volunteer_profiles profile on profile.id = assignment.volunteer_profile_id
    where v_type = 'booth'
      and v_event.event_id is not null
      and assignment.event_id = v_event.event_id
      and assignment.department_id = v_event.department_id
      and assignment.assignment_type = 'booth'
      and assignment.status <> 'cancelled'
      and profile.account_status = 'approved'
      and profile.archived_at is null
    order by profile.id, assignment.start_time nulls last, assignment.created_at
  ),
  members as (
    select * from department_members
    union all
    select * from booth_members
  )
  select
    public.ensure_volunteer_department_member_serial(v_event.department_id, member.id, public.current_volunteer_profile_id()),
    member.id,
    member.profile_photo_path,
    member.full_name,
    member.student_id,
    member.member_type,
    case when record.attendance_status = 'present' then true
      when record.attendance_status = 'absent' then false else null end,
    record.attendance_status = 'absent',
    record.remarks,
    case when v_type = 'booth' then coalesce(
      latest_booth.time_slot,
      case when member.duty_start is not null and member.duty_end is not null
        then tsrange(member.duty_start::timestamp, member.duty_end::timestamp, '[)')
        else null
      end
    ) else null end,
    greatest(record.updated_at, latest_booth.updated_at)
  from members member
  left join public.volunteer_attendance_records record
    on record.attendance_event_id = v_event.id
   and record.volunteer_profile_id = member.id
  left join lateral (
    select tsrange(booth.starts_at::timestamp, booth.ends_at::timestamp, '[)') as time_slot,
      booth.recorded_at as updated_at
    from public.volunteer_booth_attendance_records booth
    where booth.attendance_record_id = record.id
    order by booth.recorded_at desc, booth.id desc
    limit 1
  ) latest_booth on true
  order by 1, member.full_name;
end;
$$;

select public.write_club_audit_log(
  'event_volunteer_assignments.phase5_ready',
  'event_volunteer_assignment',
  null,
  null,
  jsonb_build_object(
    'phase', '5.3',
    'capability', 'event.assignment.manage',
    'booth_roster_integration', true,
    'task_system_unchanged', true
  )
);
