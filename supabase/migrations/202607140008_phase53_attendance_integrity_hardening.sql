-- Phase 5.3.1: attendance integrity hardening before attendance UX expansion.
-- System A remains canonical. Reads are side-effect free and roster eligibility
-- is shared by roster, write, and metrics functions.

alter table public.volunteer_attendance_records
  add column if not exists version integer not null default 1;

alter table public.volunteer_booth_attendance_records
  add column if not exists updated_at timestamptz not null default now(),
  add column if not exists version integer not null default 1;

alter table public.volunteer_attendance_records
  drop constraint if exists volunteer_attendance_records_version_check;
alter table public.volunteer_attendance_records
  add constraint volunteer_attendance_records_version_check check (version > 0);

alter table public.volunteer_booth_attendance_records
  drop constraint if exists volunteer_booth_attendance_records_version_check;
alter table public.volunteer_booth_attendance_records
  add constraint volunteer_booth_attendance_records_version_check check (version > 0);

drop trigger if exists set_volunteer_booth_attendance_updated_at
on public.volunteer_booth_attendance_records;
create trigger set_volunteer_booth_attendance_updated_at
before update on public.volunteer_booth_attendance_records
for each row execute function public.set_updated_at();

create table if not exists public.volunteer_attendance_corrections (
  id uuid primary key default gen_random_uuid(),
  attendance_event_id uuid not null references public.volunteer_department_attendance_events(id) on delete restrict,
  attendance_record_id uuid not null references public.volunteer_attendance_records(id) on delete restrict,
  booth_attendance_record_id uuid references public.volunteer_booth_attendance_records(id) on delete restrict,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  volunteer_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  previous_status text not null,
  new_status text not null,
  previous_remarks text,
  new_remarks text,
  reason text not null,
  corrected_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  corrected_at timestamptz not null default now(),
  constraint volunteer_attendance_corrections_status_check check (
    previous_status in ('unmarked', 'present', 'absent')
    and new_status in ('unmarked', 'present', 'absent')
  ),
  constraint volunteer_attendance_corrections_reason_check check (length(btrim(reason)) between 3 and 500)
);

create index if not exists volunteer_attendance_corrections_event_member_idx
on public.volunteer_attendance_corrections (attendance_event_id, volunteer_profile_id, corrected_at desc);

create index if not exists volunteer_attendance_corrections_record_idx
on public.volunteer_attendance_corrections (attendance_record_id, corrected_at desc);

create index if not exists volunteer_memberships_attendance_roster_idx
on public.volunteer_department_memberships (department_id, membership_status, volunteer_profile_id);

create index if not exists event_volunteer_assignments_booth_roster_idx
on public.event_volunteer_assignments (event_id, department_id, volunteer_profile_id, start_time)
where assignment_type = 'booth' and status <> 'cancelled';

-- Serial allocation belongs to membership/assignment writes, never roster reads.
create or replace function public.allocate_attendance_serial_on_membership()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if new.membership_status = 'approved' then
    if tg_op = 'INSERT'
      or (tg_op = 'UPDATE' and old.membership_status is distinct from new.membership_status) then
      perform public.ensure_volunteer_department_member_serial(
        new.department_id,
        new.volunteer_profile_id,
        coalesce(new.approved_by, public.current_volunteer_profile_id())
      );
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists allocate_attendance_serial_on_membership
on public.volunteer_department_memberships;
create trigger allocate_attendance_serial_on_membership
after insert or update of membership_status on public.volunteer_department_memberships
for each row execute function public.allocate_attendance_serial_on_membership();

create or replace function public.allocate_attendance_serial_on_booth_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if new.assignment_type = 'booth' and new.status <> 'cancelled' then
    perform public.ensure_volunteer_department_member_serial(
      new.department_id,
      new.volunteer_profile_id,
      new.assigned_by
    );
  end if;
  return new;
end;
$$;

drop trigger if exists allocate_attendance_serial_on_booth_assignment
on public.event_volunteer_assignments;
create trigger allocate_attendance_serial_on_booth_assignment
after insert or update of status, assignment_type on public.event_volunteer_assignments
for each row execute function public.allocate_attendance_serial_on_booth_assignment();

create or replace function public.backfill_attendance_member_serials()
returns table(inserted_count integer)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_inserted integer;
begin
  perform pg_advisory_xact_lock(hashtext('attendance-member-serial-backfill'));

  with candidates as (
    select membership.department_id, membership.volunteer_profile_id
    from public.volunteer_department_memberships membership
    where membership.membership_status = 'approved'
    union
    select assignment.department_id, assignment.volunteer_profile_id
    from public.event_volunteer_assignments assignment
    where assignment.assignment_type = 'booth' and assignment.status <> 'cancelled'
  ),
  missing as (
    select candidate.department_id, candidate.volunteer_profile_id
    from candidates candidate
    where not exists (
      select 1 from public.volunteer_department_member_serials serial
      where serial.department_id = candidate.department_id
        and serial.volunteer_profile_id = candidate.volunteer_profile_id
    )
  ),
  numbered as (
    select missing.*,
      row_number() over (partition by missing.department_id order by missing.volunteer_profile_id)::integer as offset_number
    from missing
  ),
  bases as (
    select numbered.department_id, coalesce(max(serial.serial_number), 0) as base_number
    from numbered
    left join public.volunteer_department_member_serials serial
      on serial.department_id = numbered.department_id
    group by numbered.department_id
  )
  insert into public.volunteer_department_member_serials (
    department_id, volunteer_profile_id, serial_number, assigned_by
  )
  select numbered.department_id, numbered.volunteer_profile_id,
    bases.base_number + numbered.offset_number, null
  from numbered
  join bases on bases.department_id = numbered.department_id
  on conflict (department_id, volunteer_profile_id) do nothing;

  get diagnostics v_inserted = row_count;
  return query select v_inserted;
end;
$$;

select * from public.backfill_attendance_member_serials();

revoke all on function public.allocate_attendance_serial_on_membership() from anon, authenticated, public;
revoke all on function public.allocate_attendance_serial_on_booth_assignment() from anon, authenticated, public;
revoke all on function public.backfill_attendance_member_serials() from anon, authenticated, public;

-- One source of truth for meeting and assignment-backed booth eligibility.
create or replace function public.get_attendance_session_roster(p_attendance_event_id uuid)
returns table(
  volunteer_profile_id uuid,
  member_type text,
  primary_booth_assignment_id uuid,
  booth_start_at timestamptz,
  booth_end_at timestamptz,
  booth_location text
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.volunteer_department_attendance_events%rowtype;
begin
  select * into v_event
  from public.volunteer_department_attendance_events
  where id = p_attendance_event_id and archived_at is null;

  if not found then
    raise exception 'Attendance session not found' using errcode = 'P0002';
  end if;

  if v_event.event_kind = 'meeting' then
    return query
    select profile.id,
      case when profile.member_category = 'panel_member' then 'Panel' else 'General' end,
      null::uuid, null::timestamptz, null::timestamptz, null::text
    from public.volunteer_department_memberships membership
    join public.volunteer_profiles profile on profile.id = membership.volunteer_profile_id
    where membership.department_id = v_event.department_id
      and membership.membership_status = 'approved'
      and profile.account_status = 'approved'
      and profile.archived_at is null;
  elsif v_event.event_kind = 'booth' and v_event.event_id is not null then
    return query
    select distinct on (profile.id)
      profile.id,
      case when profile.member_category = 'panel_member' then 'Panel' else 'General' end,
      assignment.id,
      assignment.start_time,
      assignment.end_time,
      assignment.location
    from public.event_volunteer_assignments assignment
    join public.volunteer_profiles profile on profile.id = assignment.volunteer_profile_id
    where assignment.event_id = v_event.event_id
      and assignment.department_id = v_event.department_id
      and assignment.assignment_type = 'booth'
      and assignment.status <> 'cancelled'
      and profile.account_status = 'approved'
      and profile.archived_at is null
    order by profile.id, assignment.start_time nulls last, assignment.created_at;
  end if;
end;
$$;

revoke all on function public.get_attendance_session_roster(uuid) from anon, public;
grant execute on function public.get_attendance_session_roster(uuid) to authenticated;

-- Separate selector sources. Booth sessions must be linked to an event with
-- at least one active booth duty assignment.
create or replace function public.fetch_attendance_sessions(p_event_kind text)
returns table(
  attendance_event_id uuid,
  department_id uuid,
  department_name text,
  source_event_id uuid,
  name text,
  event_date date,
  event_kind text,
  location text,
  status text,
  source text
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_kind text := lower(btrim(coalesce(p_event_kind, '')));
begin
  if v_kind not in ('meeting', 'booth') then
    raise exception 'Attendance session type must be meeting or booth' using errcode = '22023';
  end if;

  return query
  select attendance_event.id, attendance_event.department_id, department.name,
    attendance_event.event_id, attendance_event.title, attendance_event.event_date,
    attendance_event.event_kind, attendance_event.location, attendance_event.status,
    case when attendance_event.legacy_volunteer_event_id is null then 'canonical' else 'legacy_import' end
  from public.volunteer_department_attendance_events attendance_event
  join public.club_departments department on department.id = attendance_event.department_id
  where attendance_event.archived_at is null
    and attendance_event.status <> 'archived'
    and attendance_event.event_kind = v_kind
    and public.can_view_attendance_event(attendance_event.id)
    and (
      v_kind = 'meeting'
      or (
        attendance_event.event_id is not null
        and exists (
          select 1 from public.event_volunteer_assignments assignment
          where assignment.event_id = attendance_event.event_id
            and assignment.department_id = attendance_event.department_id
            and assignment.assignment_type = 'booth'
            and assignment.status <> 'cancelled'
        )
      )
    )
  order by attendance_event.event_date desc, attendance_event.title;
end;
$$;

revoke all on function public.fetch_attendance_sessions(text) from anon, public;
grant execute on function public.fetch_attendance_sessions(text) to authenticated;

create or replace function public.enforce_assignment_backed_booth_session()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.event_kind = 'booth' and new.legacy_volunteer_event_id is null then
    if new.event_id is null then
      raise exception 'Booth attendance sessions must be linked to an event assignment' using errcode = '22023';
    end if;
    if not exists (
      select 1 from public.event_volunteer_assignments assignment
      where assignment.event_id = new.event_id
        and assignment.department_id = new.department_id
        and assignment.assignment_type = 'booth'
        and assignment.status <> 'cancelled'
    ) then
      raise exception 'Booth attendance session requires an active booth assignment' using errcode = '22023';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists enforce_assignment_backed_booth_session
on public.volunteer_department_attendance_events;
create trigger enforce_assignment_backed_booth_session
before insert or update of event_kind, event_id, department_id
on public.volunteer_department_attendance_events
for each row execute function public.enforce_assignment_backed_booth_session();

revoke all on function public.enforce_assignment_backed_booth_session() from anon, authenticated, public;

create or replace function public.fetch_attendance_roster(
  p_attendance_event_id uuid,
  p_search text default null,
  p_member_type text default null,
  p_department text default null,
  p_page integer default 1,
  p_page_size integer default 50
)
returns table(
  total_count bigint,
  member_id uuid,
  member_serial integer,
  picture text,
  full_name text,
  student_id text,
  department text,
  member_type text,
  attendance_status text,
  remarks text,
  can_manage boolean,
  can_correct boolean,
  record_updated_at timestamptz,
  record_version integer,
  booth_assignment_id uuid,
  booth_start_date date,
  booth_start_time time,
  booth_end_date date,
  booth_end_time time,
  booth_slot_history jsonb
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.volunteer_department_attendance_events%rowtype;
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
  v_member_type text := lower(nullif(btrim(coalesce(p_member_type, '')), ''));
  v_department text := lower(nullif(btrim(coalesce(p_department, '')), ''));
  v_page integer := greatest(coalesce(p_page, 1), 1);
  v_page_size integer := greatest(1, least(coalesce(p_page_size, 50), 100));
  v_can_manage boolean;
  v_can_correct boolean;
begin
  select * into v_event
  from public.volunteer_department_attendance_events
  where id = p_attendance_event_id and archived_at is null;
  if not found then raise exception 'Attendance session not found' using errcode = 'P0002'; end if;
  if not public.can_view_attendance_event(v_event.id) then
    raise exception 'Not authorized to view attendance' using errcode = '42501';
  end if;

  v_can_manage := public.can_manage_attendance_event(v_event.id);
  v_can_correct := public.can_correct_attendance_event(v_event.id);

  return query
  with roster as (
    select source.*, profile.profile_photo_path, profile.full_name, profile.student_id,
      profile.academic_department,
      serial.serial_number,
      record.id as attendance_record_id,
      coalesce(record.attendance_status, 'unmarked') as current_status,
      record.remarks as current_remarks,
      record.updated_at as current_updated_at,
      coalesce(record.version, 0) as current_version
    from public.get_attendance_session_roster(v_event.id) source
    join public.volunteer_profiles profile on profile.id = source.volunteer_profile_id
    left join public.volunteer_department_member_serials serial
      on serial.department_id = v_event.department_id
     and serial.volunteer_profile_id = source.volunteer_profile_id
    left join public.volunteer_attendance_records record
      on record.attendance_event_id = v_event.id
     and record.volunteer_profile_id = source.volunteer_profile_id
  ),
  filtered as (
    select * from roster
    where (v_member_type is null or lower(roster.member_type) = v_member_type)
      and (v_department is null or lower(coalesce(roster.academic_department, '')) = v_department)
      and (
        v_search is null
        or roster.full_name ilike '%' || v_search || '%'
        or coalesce(roster.student_id, '') ilike '%' || v_search || '%'
        or coalesce(roster.serial_number::text, '') like v_search || '%'
      )
  )
  select
    count(*) over (), filtered.volunteer_profile_id, filtered.serial_number,
    filtered.profile_photo_path, filtered.full_name, filtered.student_id,
    filtered.academic_department, filtered.member_type, filtered.current_status,
    filtered.current_remarks, v_can_manage, v_can_correct,
    filtered.current_updated_at, filtered.current_version,
    filtered.primary_booth_assignment_id,
    (filtered.booth_start_at at time zone 'Asia/Dhaka')::date,
    (filtered.booth_start_at at time zone 'Asia/Dhaka')::time,
    (filtered.booth_end_at at time zone 'Asia/Dhaka')::date,
    (filtered.booth_end_at at time zone 'Asia/Dhaka')::time,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', booth.id,
        'location', booth.booth_location,
        'startAt', booth.starts_at,
        'endAt', booth.ends_at,
        'status', booth.attendance_status,
        'remarks', booth.remarks,
        'recordedAt', booth.recorded_at,
        'updatedAt', booth.updated_at,
        'version', booth.version
      ) order by booth.starts_at, booth.recorded_at)
      from public.volunteer_booth_attendance_records booth
      where booth.attendance_record_id = filtered.attendance_record_id
    ), '[]'::jsonb)
  from filtered
  order by filtered.serial_number nulls last, filtered.full_name, filtered.volunteer_profile_id
  limit v_page_size offset (v_page - 1) * v_page_size;
end;
$$;

revoke all on function public.fetch_attendance_roster(uuid, text, text, text, integer, integer) from anon, public;
grant execute on function public.fetch_attendance_roster(uuid, text, text, text, integer, integer) to authenticated;

-- Compatibility readers retain their signatures but no longer allocate serials.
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
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.volunteer_department_attendance_events%rowtype;
begin
  select * into v_event
  from public.volunteer_department_attendance_events
  where id = fetch_event_members.event_id and archived_at is null;
  if not found then raise exception 'Attendance session not found' using errcode = 'P0002'; end if;
  if v_event.event_kind <> attendance_type then
    raise exception 'Attendance type does not match the selected session' using errcode = '22023';
  end if;
  if not public.can_view_attendance_event(v_event.id) then
    raise exception 'Not authorized to view attendance' using errcode = '42501';
  end if;

  return query
  select serials.serial_number, profile.id, profile.profile_photo_path,
    profile.full_name, profile.student_id, roster.member_type,
    case when record.attendance_status = 'present' then true
      when record.attendance_status = 'absent' then false else null end,
    record.attendance_status = 'absent', record.remarks,
    case when v_event.event_kind = 'booth' and roster.booth_start_at is not null and roster.booth_end_at is not null
      then tsrange(
        (roster.booth_start_at at time zone 'Asia/Dhaka')::timestamp,
        (roster.booth_end_at at time zone 'Asia/Dhaka')::timestamp,
        '[)'
      ) else null end,
    record.updated_at
  from public.get_attendance_session_roster(v_event.id) roster
  join public.volunteer_profiles profile on profile.id = roster.volunteer_profile_id
  left join public.volunteer_department_member_serials serials
    on serials.department_id = v_event.department_id
   and serials.volunteer_profile_id = roster.volunteer_profile_id
  left join public.volunteer_attendance_records record
    on record.attendance_event_id = v_event.id
   and record.volunteer_profile_id = roster.volunteer_profile_id
  order by serials.serial_number nulls last, profile.full_name;
end;
$$;

create or replace function public.get_event_volunteers(p_attendance_event_id uuid)
returns table(
  attendance_record_id uuid,
  volunteer_profile_id uuid,
  serial_number integer,
  picture_url text,
  full_name text,
  student_id text,
  member_type text,
  attendance_status text,
  remarks text,
  booth_records jsonb
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.volunteer_department_attendance_events%rowtype;
begin
  select * into v_event from public.volunteer_department_attendance_events
  where id = p_attendance_event_id and archived_at is null;
  if not found then raise exception 'Attendance session not found' using errcode = 'P0002'; end if;
  if not public.can_view_attendance_event(v_event.id) then
    raise exception 'Not authorized to view attendance' using errcode = '42501';
  end if;

  return query
  select record.id, profile.id, serials.serial_number, profile.profile_photo_path,
    profile.full_name, profile.student_id, roster.member_type,
    coalesce(record.attendance_status, 'unmarked'), record.remarks,
    coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', booth.id, 'location', booth.booth_location,
        'startAt', booth.starts_at, 'endAt', booth.ends_at,
        'status', booth.attendance_status, 'remarks', booth.remarks,
        'recordedAt', booth.recorded_at, 'updatedAt', booth.updated_at,
        'version', booth.version
      ) order by booth.starts_at, booth.recorded_at)
      from public.volunteer_booth_attendance_records booth
      where booth.attendance_record_id = record.id
    ), '[]'::jsonb)
  from public.get_attendance_session_roster(v_event.id) roster
  join public.volunteer_profiles profile on profile.id = roster.volunteer_profile_id
  left join public.volunteer_department_member_serials serials
    on serials.department_id = v_event.department_id
   and serials.volunteer_profile_id = roster.volunteer_profile_id
  left join public.volunteer_attendance_records record
    on record.attendance_event_id = v_event.id
   and record.volunteer_profile_id = roster.volunteer_profile_id
  order by serials.serial_number nulls last, profile.full_name;
end;
$$;

create or replace function public.save_attendance(event_id uuid, attendance_type text, attendance_data jsonb)
returns table(saved_count integer)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_event public.volunteer_department_attendance_events%rowtype;
  v_type text := lower(btrim(coalesce(attendance_type, 'meeting')));
  v_item jsonb;
  v_member_id uuid;
  v_present boolean;
  v_absent boolean;
  v_status text;
  v_remarks text;
  v_expected_updated_at timestamptz;
  v_correction_reason text;
  v_slot_start timestamptz;
  v_slot_end timestamptz;
  v_slot_location text;
  v_record public.volunteer_attendance_records%rowtype;
  v_previous_record public.volunteer_attendance_records%rowtype;
  v_record_exists boolean;
  v_booth public.volunteer_booth_attendance_records%rowtype;
  v_previous_booth public.volunteer_booth_attendance_records%rowtype;
  v_booth_exists boolean;
  v_is_correction boolean;
  v_saved integer := 0;
begin
  if v_actor is null then raise exception 'Authentication required' using errcode = '42501'; end if;
  if v_type not in ('meeting', 'booth') then raise exception 'Invalid attendance type' using errcode = '22023'; end if;

  select * into v_event
  from public.volunteer_department_attendance_events
  where id = save_attendance.event_id and archived_at is null
  for update;
  if not found then raise exception 'Attendance session not found' using errcode = 'P0002'; end if;
  if v_event.event_kind <> v_type then
    raise exception 'Attendance type does not match the selected session' using errcode = '22023';
  end if;
  if v_type = 'booth' and v_event.event_id is null then
    raise exception 'Booth attendance requires an assignment-backed session' using errcode = '22023';
  end if;
  if not public.can_manage_attendance_event(v_event.id) then
    raise exception 'Not authorized to manage attendance' using errcode = '42501';
  end if;
  if v_event.status <> 'active' and not public.can_correct_attendance_event(v_event.id) then
    raise exception 'Completed attendance requires correction permission' using errcode = '42501';
  end if;
  if jsonb_typeof(attendance_data) <> 'array' then
    raise exception 'attendance_data must be a JSON array' using errcode = '22023';
  end if;

  for v_item in select * from jsonb_array_elements(attendance_data)
  loop
    v_member_id := nullif(v_item->>'memberId', '')::uuid;
    v_present := coalesce((v_item->>'present')::boolean, false);
    v_absent := coalesce((v_item->>'absent')::boolean, false);
    v_remarks := nullif(btrim(coalesce(v_item->>'remarks', '')), '');
    v_expected_updated_at := nullif(v_item->>'expectedUpdatedAt', '')::timestamptz;
    v_correction_reason := nullif(btrim(coalesce(v_item->>'correctionReason', '')), '');
    v_slot_start := nullif(v_item->>'slotStart', '')::timestamptz;
    v_slot_end := nullif(v_item->>'slotEnd', '')::timestamptz;
    v_slot_location := nullif(btrim(coalesce(v_item->>'slotLocation', '')), '');

    if v_member_id is null then raise exception 'Attendance member is required' using errcode = '22023'; end if;
    if v_present and v_absent then
      raise exception 'Present and absent cannot both be selected' using errcode = '22023';
    end if;
    v_status := case when v_present then 'present' when v_absent then 'absent' else 'unmarked' end;

    if not exists (
      select 1 from public.get_attendance_session_roster(v_event.id) roster
      where roster.volunteer_profile_id = v_member_id
    ) then
      raise exception 'Volunteer is not in the attendance session roster' using errcode = '42501';
    end if;

    select * into v_record
    from public.volunteer_attendance_records record
    where record.attendance_event_id = v_event.id
      and record.volunteer_profile_id = v_member_id
    for update;
    v_record_exists := found;

    if v_record_exists then
      v_previous_record := v_record;
      if v_expected_updated_at is null or v_record.updated_at is distinct from v_expected_updated_at then
        raise exception 'Attendance record changed after it was loaded' using errcode = '40001';
      end if;
    end if;

    if v_type = 'meeting' then
      v_is_correction := v_record_exists
        and v_record.attendance_status in ('present', 'absent')
        and (
          v_record.attendance_status is distinct from v_status
          or v_record.remarks is distinct from v_remarks
        );

      if v_is_correction then
        if not public.can_correct_attendance_event(v_event.id) then
          raise exception 'Changing marked attendance requires correction permission' using errcode = '42501';
        end if;
        if v_correction_reason is null or length(v_correction_reason) < 3 then
          raise exception 'Attendance correction reason is required' using errcode = '22023';
        end if;
      end if;

      insert into public.volunteer_attendance_records (
        attendance_event_id, department_id, volunteer_profile_id, attendance_status,
        remarks, recorded_by, recorded_at
      ) values (
        v_event.id, v_event.department_id, v_member_id, v_status,
        v_remarks, v_actor, now()
      )
      on conflict (attendance_event_id, volunteer_profile_id)
      do update set
        attendance_status = excluded.attendance_status,
        remarks = excluded.remarks,
        recorded_by = excluded.recorded_by,
        recorded_at = excluded.recorded_at,
        version = public.volunteer_attendance_records.version + 1,
        updated_at = now()
      returning * into v_record;

      if v_is_correction then
        insert into public.volunteer_attendance_corrections (
          attendance_event_id, attendance_record_id, department_id, volunteer_profile_id,
          previous_status, new_status, previous_remarks, new_remarks, reason, corrected_by
        ) values (
          v_event.id, v_record.id, v_event.department_id, v_member_id,
          v_previous_record.attendance_status, v_record.attendance_status,
          v_previous_record.remarks, v_record.remarks, v_correction_reason, v_actor
        );
      end if;
    else
      select roster.booth_start_at, roster.booth_end_at, roster.booth_location
      into v_slot_start, v_slot_end, v_slot_location
      from public.get_attendance_session_roster(v_event.id) roster
      where roster.volunteer_profile_id = v_member_id
        and v_slot_start is null
        and v_slot_end is null;

      -- Explicit structured values override the assignment slot when supplied.
      v_slot_start := coalesce(nullif(v_item->>'slotStart', '')::timestamptz, v_slot_start);
      v_slot_end := coalesce(nullif(v_item->>'slotEnd', '')::timestamptz, v_slot_end);
      v_slot_location := coalesce(nullif(btrim(coalesce(v_item->>'slotLocation', '')), ''), v_slot_location, nullif(btrim(v_event.location), ''), 'Booth');

      if v_slot_start is null or v_slot_end is null or v_slot_end <= v_slot_start then
        raise exception 'Booth attendance requires a valid assigned start and end time' using errcode = '22023';
      end if;

      insert into public.volunteer_attendance_records (
        attendance_event_id, department_id, volunteer_profile_id, attendance_status,
        remarks, recorded_by, recorded_at
      ) values (
        v_event.id, v_event.department_id, v_member_id, 'unmarked',
        null, v_actor, now()
      )
      on conflict (attendance_event_id, volunteer_profile_id)
      do update set
        recorded_by = excluded.recorded_by,
        recorded_at = excluded.recorded_at,
        version = public.volunteer_attendance_records.version + 1,
        updated_at = now()
      returning * into v_record;

      select * into v_booth
      from public.volunteer_booth_attendance_records booth
      where booth.attendance_record_id = v_record.id
        and booth.starts_at = v_slot_start
        and booth.ends_at = v_slot_end
      order by booth.created_at
      limit 1
      for update;
      v_booth_exists := found;
      if v_booth_exists then v_previous_booth := v_booth; end if;

      v_is_correction := v_booth_exists
        and v_booth.attendance_status in ('present', 'absent')
        and (
          v_booth.attendance_status is distinct from v_status
          or v_booth.remarks is distinct from v_remarks
        );

      if v_is_correction then
        if not public.can_correct_attendance_event(v_event.id) then
          raise exception 'Changing marked booth attendance requires correction permission' using errcode = '42501';
        end if;
        if v_correction_reason is null or length(v_correction_reason) < 3 then
          raise exception 'Attendance correction reason is required' using errcode = '22023';
        end if;
      end if;

      if v_booth_exists then
        update public.volunteer_booth_attendance_records
        set attendance_status = v_status,
            remarks = v_remarks,
            booth_location = v_slot_location,
            timeslot_label = to_char(v_slot_start at time zone 'Asia/Dhaka', 'YYYY-MM-DD HH24:MI')
              || ' - ' || to_char(v_slot_end at time zone 'Asia/Dhaka', 'YYYY-MM-DD HH24:MI'),
            recorded_by = v_actor,
            recorded_at = now(),
            version = version + 1,
            updated_at = now()
        where id = v_booth.id
        returning * into v_booth;
      else
        insert into public.volunteer_booth_attendance_records (
          attendance_record_id, booth_location, timeslot_label, starts_at, ends_at,
          attendance_status, remarks, recorded_by, recorded_at
        ) values (
          v_record.id, v_slot_location,
          to_char(v_slot_start at time zone 'Asia/Dhaka', 'YYYY-MM-DD HH24:MI')
            || ' - ' || to_char(v_slot_end at time zone 'Asia/Dhaka', 'YYYY-MM-DD HH24:MI'),
          v_slot_start, v_slot_end, v_status, v_remarks, v_actor, now()
        ) returning * into v_booth;
      end if;

      update public.volunteer_attendance_records parent
      set attendance_status = summary.attendance_status,
          remarks = v_remarks,
          recorded_by = v_actor,
          recorded_at = now(),
          version = parent.version + 1,
          updated_at = now()
      from (
        select case
          when bool_or(booth.attendance_status = 'present') then 'present'
          when bool_or(booth.attendance_status = 'absent') then 'absent'
          else 'unmarked'
        end as attendance_status
        from public.volunteer_booth_attendance_records booth
        where booth.attendance_record_id = v_record.id
      ) summary
      where parent.id = v_record.id
      returning parent.* into v_record;

      if v_is_correction then
        insert into public.volunteer_attendance_corrections (
          attendance_event_id, attendance_record_id, booth_attendance_record_id,
          department_id, volunteer_profile_id, previous_status, new_status,
          previous_remarks, new_remarks, reason, corrected_by
        ) values (
          v_event.id, v_record.id, v_booth.id, v_event.department_id, v_member_id,
          v_previous_booth.attendance_status, v_booth.attendance_status,
          v_previous_booth.remarks, v_booth.remarks, v_correction_reason, v_actor
        );
      end if;
    end if;

    v_saved := v_saved + 1;
  end loop;

  perform public.write_club_audit_log(
    'VOLUNTEER_ATTENDANCE_SAVED', 'volunteer_attendance_event', v_event.id,
    v_event.department_id,
    jsonb_build_object('attendance_type', v_type, 'saved_count', v_saved)
  );
  return query select v_saved;
end;
$$;

create or replace function public.fetch_attendance_metrics(event_id uuid)
returns table(
  total_members bigint,
  present_count bigint,
  absent_count bigint,
  unmarked_count bigint,
  most_active_member text,
  most_active_member_id uuid,
  most_irregular_member text,
  most_irregular_member_id uuid
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event public.volunteer_department_attendance_events%rowtype;
begin
  select * into v_event
  from public.volunteer_department_attendance_events
  where id = fetch_attendance_metrics.event_id and archived_at is null;
  if not found then raise exception 'Attendance session not found' using errcode = 'P0002'; end if;
  if not public.can_view_attendance_event(v_event.id) then
    raise exception 'Not authorized to view attendance metrics' using errcode = '42501';
  end if;

  return query
  with roster as (
    select source.volunteer_profile_id
    from public.get_attendance_session_roster(v_event.id) source
  ),
  current_rows as (
    select roster.volunteer_profile_id, coalesce(record.attendance_status, 'unmarked') as attendance_status
    from roster
    left join public.volunteer_attendance_records record
      on record.attendance_event_id = v_event.id
     and record.volunteer_profile_id = roster.volunteer_profile_id
  ),
  history as (
    select profile.id, profile.full_name,
      count(*) filter (where record.attendance_status = 'present')::numeric as present_total,
      count(*) filter (where record.attendance_status in ('present', 'absent'))::numeric as marked_total
    from roster
    join public.volunteer_profiles profile on profile.id = roster.volunteer_profile_id
    join public.volunteer_attendance_records record on record.volunteer_profile_id = roster.volunteer_profile_id
    join public.volunteer_department_attendance_events attendance_event
      on attendance_event.id = record.attendance_event_id
     and attendance_event.department_id = v_event.department_id
    group by profile.id, profile.full_name
  ),
  ranked as (
    select id, full_name, present_total / nullif(marked_total, 0) as presence_rate, marked_total
    from history where marked_total > 0
  )
  select
    (select count(*) from current_rows)::bigint,
    (select count(*) from current_rows where attendance_status = 'present')::bigint,
    (select count(*) from current_rows where attendance_status = 'absent')::bigint,
    (select count(*) from current_rows where attendance_status = 'unmarked')::bigint,
    (select full_name from ranked order by presence_rate desc, marked_total desc, full_name limit 1),
    (select id from ranked order by presence_rate desc, marked_total desc, full_name limit 1),
    (select full_name from ranked order by presence_rate asc, marked_total desc, full_name limit 1),
    (select id from ranked order by presence_rate asc, marked_total desc, full_name limit 1);
end;
$$;

alter table public.volunteer_attendance_corrections enable row level security;
revoke all on table public.volunteer_attendance_corrections from anon, authenticated;
grant select on table public.volunteer_attendance_corrections to authenticated;

create policy "Scoped staff can read attendance corrections"
on public.volunteer_attendance_corrections for select to authenticated
using (public.can_view_attendance_event(attendance_event_id));

select public.write_club_audit_log(
  'attendance.phase53_integrity_ready', 'attendance', null, null,
  jsonb_build_object(
    'phase', '5.3.1',
    'paginated_roster', true,
    'read_side_effects_removed', true,
    'booth_assignment_roster', true,
    'optimistic_concurrency', true,
    'correction_history', true
  )
);
