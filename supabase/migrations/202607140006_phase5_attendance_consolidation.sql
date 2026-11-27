-- Phase 5.1/5.2: attendance capability hardening and canonical consolidation.
-- System A remains canonical. System B is retained as read-only historical compatibility.

insert into public.system_permissions (
  permission_key, module_key, name, description, risk_level,
  supports_global_scope, supports_department_scope, supports_event_scope, supports_record_scope
)
values
  ('attendance.view', 'attendance', 'View attendance', 'View attendance within an authorized scope.', 'normal', true, true, true, false),
  ('attendance.manage', 'attendance', 'Manage attendance', 'Create sessions and record initial attendance.', 'elevated', true, true, true, true),
  ('attendance.report', 'attendance', 'Report attendance', 'View attendance summaries and operational reports.', 'elevated', true, true, true, false),
  ('attendance.correct', 'attendance', 'Correct attendance', 'Correct an existing marked attendance record.', 'sensitive', true, true, true, true)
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

-- Department roles are the normal attendance authority. Super Admin continues
-- to resolve every capability through has_effective_permission().
insert into public.department_role_permission_policies (
  department_role, permission_id, effect, scope_rule
)
select policy.department_role, permission.id, 'allow', policy.scope_rule
from (values
  ('department_head', 'attendance.view', 'own_department'),
  ('department_head', 'attendance.manage', 'own_department'),
  ('department_head', 'attendance.report', 'own_department'),
  ('department_head', 'attendance.correct', 'own_department'),
  ('deputy_head', 'attendance.view', 'own_department'),
  ('deputy_head', 'attendance.manage', 'own_department'),
  ('deputy_head', 'attendance.report', 'own_department'),
  ('executive', 'attendance.view', 'own_department')
) as policy(department_role, permission_key, scope_rule)
join public.system_permissions permission on permission.permission_key = policy.permission_key
on conflict do nothing;

alter table public.volunteer_department_attendance_events
  add column if not exists legacy_volunteer_event_id uuid references public.volunteer_events(id) on delete set null;

alter table public.volunteer_attendance_records
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists legacy_volunteer_attendance_id uuid references public.volunteer_attendance(id) on delete set null;

alter table public.volunteer_booth_attendance_records
  add column if not exists legacy_volunteer_attendance_id uuid references public.volunteer_attendance(id) on delete set null;

alter table public.volunteer_booth_attendance_records
  drop constraint if exists volunteer_booth_attendance_records_status_check;

alter table public.volunteer_booth_attendance_records
  add constraint volunteer_booth_attendance_records_status_check
  check (attendance_status in ('unmarked', 'present', 'absent'));

create unique index if not exists volunteer_attendance_events_legacy_type_idx
on public.volunteer_department_attendance_events (legacy_volunteer_event_id, event_kind)
where legacy_volunteer_event_id is not null;

create unique index if not exists volunteer_attendance_records_legacy_idx
on public.volunteer_attendance_records (legacy_volunteer_attendance_id)
where legacy_volunteer_attendance_id is not null;

create unique index if not exists volunteer_booth_attendance_records_legacy_idx
on public.volunteer_booth_attendance_records (legacy_volunteer_attendance_id)
where legacy_volunteer_attendance_id is not null;

create or replace function public.can_view_attendance_department(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.is_active_approved_volunteer()
    and (
      public.has_effective_permission('attendance.view', 'global', null)
      or public.has_effective_permission('attendance.view', 'department', p_department_id)
      or public.has_effective_permission('attendance.report', 'global', null)
      or public.has_effective_permission('attendance.report', 'department', p_department_id)
    );
$$;

create or replace function public.can_manage_attendance_department(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.is_active_approved_volunteer()
    and (
      public.has_effective_permission('attendance.manage', 'global', null)
      or public.has_effective_permission('attendance.manage', 'department', p_department_id)
    );
$$;

create or replace function public.can_report_attendance_department(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.is_active_approved_volunteer()
    and (
      public.has_effective_permission('attendance.report', 'global', null)
      or public.has_effective_permission('attendance.report', 'department', p_department_id)
    );
$$;

create or replace function public.can_correct_attendance_department(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.is_active_approved_volunteer()
    and (
      public.has_effective_permission('attendance.correct', 'global', null)
      or public.has_effective_permission('attendance.correct', 'department', p_department_id)
    );
$$;

create or replace function public.can_view_attendance_event(p_attendance_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.volunteer_department_attendance_events attendance_event
    where attendance_event.id = p_attendance_event_id
      and attendance_event.archived_at is null
      and (
        public.can_view_attendance_department(attendance_event.department_id)
        or (
          attendance_event.event_id is not null
          and public.is_active_approved_volunteer()
          and public.has_effective_permission('attendance.view', 'event', attendance_event.event_id)
        )
      )
  );
$$;

create or replace function public.can_manage_attendance_event(p_attendance_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.volunteer_department_attendance_events attendance_event
    where attendance_event.id = p_attendance_event_id
      and attendance_event.archived_at is null
      and (
        public.can_manage_attendance_department(attendance_event.department_id)
        or (
          attendance_event.event_id is not null
          and public.is_active_approved_volunteer()
          and public.has_effective_permission('attendance.manage', 'event', attendance_event.event_id)
        )
      )
  );
$$;

create or replace function public.can_correct_attendance_event(p_attendance_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.volunteer_department_attendance_events attendance_event
    where attendance_event.id = p_attendance_event_id
      and attendance_event.archived_at is null
      and (
        public.can_correct_attendance_department(attendance_event.department_id)
        or (
          attendance_event.event_id is not null
          and public.is_active_approved_volunteer()
          and public.has_effective_permission('attendance.correct', 'event', attendance_event.event_id)
        )
      )
  );
$$;

-- Compatibility helpers now resolve exclusively through attendance capabilities.
create or replace function public.can_view_volunteer_department(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.can_view_attendance_department(p_department_id);
$$;

create or replace function public.can_manage_volunteer_department_attendance(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.can_manage_attendance_department(p_department_id);
$$;

create or replace function public.backfill_legacy_volunteer_attendance()
returns table(
  legacy_meeting_rows bigint,
  canonical_meeting_rows bigint,
  legacy_booth_rows bigint,
  canonical_booth_rows bigint
)
language plpgsql
set search_path = public, auth, pg_temp
as $$
declare
  v_source record;
begin
  -- One canonical session is created per legacy event and attendance type.
  for v_source in
    select legacy_event.*, kinds.attendance_type
    from public.volunteer_events legacy_event
    cross join lateral (
      select distinct legacy_attendance.attendance_type
      from public.volunteer_attendance legacy_attendance
      where legacy_attendance.event_id = legacy_event.id
      union all
      select 'meeting'::text
      where not exists (
        select 1 from public.volunteer_attendance existing
        where existing.event_id = legacy_event.id
      )
    ) kinds
  loop
    insert into public.volunteer_department_attendance_events (
      department_id, event_id, title, event_date, event_kind, location, status,
      created_by, created_at, updated_at, archived_at, legacy_volunteer_event_id
    )
    values (
      v_source.department_id, v_source.source_event_id, v_source.name,
      v_source.event_date, v_source.attendance_type, v_source.location,
      v_source.status, v_source.created_by, v_source.created_at,
      v_source.updated_at, v_source.archived_at, v_source.id
    )
    on conflict (legacy_volunteer_event_id, event_kind)
      where legacy_volunteer_event_id is not null
    do nothing;
  end loop;

  insert into public.volunteer_attendance_records (
    attendance_event_id, department_id, volunteer_profile_id, attendance_status,
    remarks, recorded_by, recorded_at, created_at, updated_at,
    legacy_volunteer_attendance_id
  )
  select
    canonical_event.id,
    canonical_event.department_id,
    legacy_attendance.member_id,
    case
      when legacy_attendance.present is true then 'present'
      when legacy_attendance.present is false then 'absent'
      else 'unmarked'
    end,
    legacy_attendance.remarks,
    legacy_attendance.recorded_by,
    legacy_attendance.recorded_at,
    legacy_attendance.created_at,
    legacy_attendance.updated_at,
    legacy_attendance.id
  from public.volunteer_attendance legacy_attendance
  join public.volunteer_department_attendance_events canonical_event
    on canonical_event.legacy_volunteer_event_id = legacy_attendance.event_id
   and canonical_event.event_kind = 'meeting'
  where legacy_attendance.attendance_type = 'meeting'
  on conflict (legacy_volunteer_attendance_id)
    where legacy_volunteer_attendance_id is not null
  do nothing;

  -- Booth shifts share one canonical parent per session/member. Every legacy
  -- shift is retained in the booth child table with its own lineage ID.
  insert into public.volunteer_attendance_records (
    attendance_event_id, department_id, volunteer_profile_id, attendance_status,
    remarks, recorded_by, recorded_at, created_at, updated_at
  )
  select
    canonical_event.id,
    canonical_event.department_id,
    legacy_attendance.member_id,
    case
      when bool_or(legacy_attendance.present is true) then 'present'
      when bool_or(legacy_attendance.present is false) then 'absent'
      else 'unmarked'
    end,
    (array_agg(legacy_attendance.remarks order by legacy_attendance.updated_at desc)
      filter (where legacy_attendance.remarks is not null))[1],
    (array_agg(legacy_attendance.recorded_by order by legacy_attendance.updated_at desc)
      filter (where legacy_attendance.recorded_by is not null))[1],
    max(legacy_attendance.recorded_at),
    min(legacy_attendance.created_at),
    max(legacy_attendance.updated_at)
  from public.volunteer_attendance legacy_attendance
  join public.volunteer_department_attendance_events canonical_event
    on canonical_event.legacy_volunteer_event_id = legacy_attendance.event_id
   and canonical_event.event_kind = 'booth'
  where legacy_attendance.attendance_type = 'booth'
  group by canonical_event.id, canonical_event.department_id, legacy_attendance.member_id
  on conflict (attendance_event_id, volunteer_profile_id)
  do update set
    attendance_status = excluded.attendance_status,
    remarks = excluded.remarks,
    recorded_by = excluded.recorded_by,
    recorded_at = excluded.recorded_at,
    created_at = least(volunteer_attendance_records.created_at, excluded.created_at),
    updated_at = greatest(volunteer_attendance_records.updated_at, excluded.updated_at);

  insert into public.volunteer_booth_attendance_records (
    attendance_record_id, booth_location, timeslot_label, starts_at, ends_at,
    attendance_status, remarks, recorded_by, recorded_at, created_at,
    legacy_volunteer_attendance_id
  )
  select
    canonical_record.id,
    coalesce(nullif(btrim(canonical_event.location), ''), 'Booth'),
    coalesce(
      to_char(lower(legacy_attendance.time_slot), 'YYYY-MM-DD HH24:MI')
        || ' - ' || to_char(upper(legacy_attendance.time_slot), 'YYYY-MM-DD HH24:MI'),
      'Booth duty'
    ),
    lower(legacy_attendance.time_slot) at time zone current_setting('TimeZone'),
    upper(legacy_attendance.time_slot) at time zone current_setting('TimeZone'),
    case
      when legacy_attendance.present is true then 'present'
      when legacy_attendance.present is false then 'absent'
      else 'unmarked'
    end,
    legacy_attendance.remarks,
    legacy_attendance.recorded_by,
    coalesce(legacy_attendance.recorded_at, legacy_attendance.created_at),
    legacy_attendance.created_at,
    legacy_attendance.id
  from public.volunteer_attendance legacy_attendance
  join public.volunteer_department_attendance_events canonical_event
    on canonical_event.legacy_volunteer_event_id = legacy_attendance.event_id
   and canonical_event.event_kind = 'booth'
  join public.volunteer_attendance_records canonical_record
    on canonical_record.attendance_event_id = canonical_event.id
   and canonical_record.volunteer_profile_id = legacy_attendance.member_id
  where legacy_attendance.attendance_type = 'booth'
  on conflict (legacy_volunteer_attendance_id)
    where legacy_volunteer_attendance_id is not null
  do nothing;

  return query
  select
    (select count(*) from public.volunteer_attendance where attendance_type = 'meeting'),
    (select count(*) from public.volunteer_attendance_records where legacy_volunteer_attendance_id is not null),
    (select count(*) from public.volunteer_attendance where attendance_type = 'booth'),
    (select count(*) from public.volunteer_booth_attendance_records where legacy_volunteer_attendance_id is not null);
end;
$$;

select * from public.backfill_legacy_volunteer_attendance();

create or replace function public.fetch_canonical_attendance_events()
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
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    attendance_event.id,
    attendance_event.department_id,
    department.name,
    attendance_event.event_id,
    attendance_event.title,
    attendance_event.event_date,
    attendance_event.event_kind,
    attendance_event.location,
    attendance_event.status,
    case when attendance_event.legacy_volunteer_event_id is null
      then 'canonical' else 'legacy_import' end
  from public.volunteer_department_attendance_events attendance_event
  join public.club_departments department on department.id = attendance_event.department_id
  where attendance_event.archived_at is null
    and attendance_event.status <> 'archived'
    and public.can_view_attendance_event(attendance_event.id)
  order by attendance_event.event_date desc, attendance_event.title;
$$;

-- Compatibility list now exposes canonical session IDs through event_id.
create or replace function public.fetch_volunteer_events()
returns table(event_id uuid, name text, event_date date, location text, status text)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    attendance_event.id,
    attendance_event.title,
    attendance_event.event_date,
    attendance_event.location,
    attendance_event.status
  from public.volunteer_department_attendance_events attendance_event
  where attendance_event.archived_at is null
    and attendance_event.status <> 'archived'
    and public.can_view_attendance_event(attendance_event.id)
  order by attendance_event.event_date desc, attendance_event.title;
$$;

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
  where id = fetch_event_members.event_id
    and archived_at is null;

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
  select
    public.ensure_volunteer_department_member_serial(v_event.department_id, profile.id, public.current_volunteer_profile_id()),
    profile.id,
    profile.profile_photo_path,
    profile.full_name,
    profile.student_id,
    case when membership.department_role in ('department_head', 'deputy_head', 'coordinator', 'executive')
      then 'Panel' else 'General' end,
    case when record.attendance_status = 'present' then true
      when record.attendance_status = 'absent' then false else null end,
    record.attendance_status = 'absent',
    record.remarks,
    case when v_type = 'booth' then latest_booth.time_slot else null end,
    greatest(record.updated_at, latest_booth.updated_at)
  from public.volunteer_department_memberships membership
  join public.volunteer_profiles profile on profile.id = membership.volunteer_profile_id
  left join public.volunteer_attendance_records record
    on record.attendance_event_id = v_event.id
   and record.volunteer_profile_id = profile.id
  left join lateral (
    select
      tsrange(booth.starts_at::timestamp, booth.ends_at::timestamp, '[)') as time_slot,
      booth.recorded_at as updated_at
    from public.volunteer_booth_attendance_records booth
    where booth.attendance_record_id = record.id
    order by booth.recorded_at desc, booth.id desc
    limit 1
  ) latest_booth on true
  where membership.department_id = v_event.department_id
    and membership.membership_status = 'approved'
    and profile.account_status = 'approved'
    and profile.archived_at is null
  order by 1, profile.full_name;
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
  v_type text := coalesce(nullif(attendance_type, ''), 'meeting');
  v_item jsonb;
  v_member_id uuid;
  v_present boolean;
  v_absent boolean;
  v_status text;
  v_remarks text;
  v_time_slot tsrange;
  v_record public.volunteer_attendance_records%rowtype;
  v_existing_booth public.volunteer_booth_attendance_records%rowtype;
  v_saved integer := 0;
begin
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  if v_type not in ('meeting', 'booth') then
    raise exception 'Invalid attendance type' using errcode = '22023';
  end if;

  select * into v_event
  from public.volunteer_department_attendance_events
  where id = save_attendance.event_id
    and archived_at is null
  for update;

  if not found then
    raise exception 'Attendance event not found' using errcode = 'P0002';
  end if;

  if v_event.event_kind <> v_type then
    raise exception 'Attendance type does not match the selected session' using errcode = '22023';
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
    v_time_slot := case
      when v_type = 'booth' and nullif(v_item->>'timeSlot', '') is not null
        then (v_item->>'timeSlot')::tsrange
      else null
    end;

    if v_present and v_absent then
      raise exception 'Present and absent cannot both be selected' using errcode = '22023';
    end if;

    v_status := case when v_present then 'present' when v_absent then 'absent' else 'unmarked' end;

    if v_type = 'booth' and v_status <> 'unmarked' and v_time_slot is null then
      raise exception 'Booth attendance requires a time slot' using errcode = '22023';
    end if;

    if not exists (
      select 1 from public.volunteer_department_memberships membership
      where membership.department_id = v_event.department_id
        and membership.volunteer_profile_id = v_member_id
        and membership.membership_status = 'approved'
    ) then
      raise exception 'Member is not assigned to this department' using errcode = '42501';
    end if;

    select * into v_record
    from public.volunteer_attendance_records
    where attendance_event_id = v_event.id
      and volunteer_profile_id = v_member_id
    for update;

    if v_type = 'meeting'
      and found
      and v_record.attendance_status in ('present', 'absent')
      and (v_record.attendance_status is distinct from v_status or v_record.remarks is distinct from v_remarks)
      and not public.can_correct_attendance_event(v_event.id) then
      raise exception 'Changing marked attendance requires correction permission' using errcode = '42501';
    end if;

    if v_type = 'meeting' then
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
        updated_at = now()
      returning * into v_record;
    else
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
        updated_at = now()
      returning * into v_record;
    end if;

    if v_type = 'booth' and v_time_slot is not null then
      perform pg_advisory_xact_lock(hashtextextended(v_record.id::text || v_time_slot::text, 0));

      select * into v_existing_booth
      from public.volunteer_booth_attendance_records booth
      where booth.attendance_record_id = v_record.id
        and booth.starts_at = lower(v_time_slot) at time zone current_setting('TimeZone')
        and booth.ends_at = upper(v_time_slot) at time zone current_setting('TimeZone')
      order by booth.created_at
      limit 1
      for update;

      if found then
        if v_existing_booth.attendance_status in ('present', 'absent')
          and (v_existing_booth.attendance_status is distinct from v_status
          or v_existing_booth.remarks is distinct from v_remarks)
          and not public.can_correct_attendance_event(v_event.id) then
          raise exception 'Changing marked booth attendance requires correction permission' using errcode = '42501';
        end if;

        update public.volunteer_booth_attendance_records
        set attendance_status = v_status,
            remarks = v_remarks,
            recorded_by = v_actor,
            recorded_at = now()
        where id = v_existing_booth.id;
      else
        insert into public.volunteer_booth_attendance_records (
          attendance_record_id, booth_location, timeslot_label, starts_at, ends_at,
          attendance_status, remarks, recorded_by, recorded_at
        ) values (
          v_record.id,
          coalesce(nullif(btrim(v_event.location), ''), 'Booth'),
          to_char(lower(v_time_slot), 'YYYY-MM-DD HH24:MI') || ' - ' || to_char(upper(v_time_slot), 'YYYY-MM-DD HH24:MI'),
          lower(v_time_slot) at time zone current_setting('TimeZone'),
          upper(v_time_slot) at time zone current_setting('TimeZone'),
          v_status, v_remarks, v_actor, now()
        );
      end if;

      update public.volunteer_attendance_records parent
      set attendance_status = summary.attendance_status,
          remarks = v_remarks,
          recorded_by = v_actor,
          recorded_at = now(),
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
      where parent.id = v_record.id;
    end if;

    perform public.ensure_volunteer_department_member_serial(v_event.department_id, v_member_id, v_actor);
    v_saved := v_saved + 1;
  end loop;

  perform public.write_club_audit_log(
    'VOLUNTEER_ATTENDANCE_SAVED',
    'volunteer_attendance_event',
    v_event.id,
    v_event.department_id,
    jsonb_build_object('attendance_type', v_type, 'saved_count', v_saved)
  );

  return query select v_saved;
end;
$$;

-- Preserve the original System A write API while routing it through the same
-- capability and correction checks as the compatibility API.
create or replace function public.submit_attendance(
  p_attendance_event_id uuid,
  p_records jsonb
)
returns table(saved_count integer)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_event_kind text;
  v_payload jsonb;
begin
  select event_kind into v_event_kind
  from public.volunteer_department_attendance_events
  where id = p_attendance_event_id
    and archived_at is null;

  if v_event_kind is null then
    raise exception 'Attendance event not found' using errcode = 'P0002';
  end if;

  if jsonb_typeof(p_records) <> 'array' then
    raise exception 'Attendance records must be a JSON array' using errcode = '22023';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'memberId', item->>'volunteerProfileId',
    'present', item->>'status' = 'present',
    'absent', item->>'status' = 'absent',
    'remarks', item->>'remarks',
    'timeSlot', item->>'timeSlot'
  )), '[]'::jsonb)
  into v_payload
  from jsonb_array_elements(p_records) item;

  return query
  select result.saved_count
  from public.save_attendance(p_attendance_event_id, v_event_kind, v_payload) result;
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
  where id = fetch_attendance_metrics.event_id
    and archived_at is null;

  if not found then
    raise exception 'Attendance event not found' using errcode = 'P0002';
  end if;

  if not public.can_view_attendance_event(v_event.id) then
    raise exception 'Not authorized to view attendance metrics' using errcode = '42501';
  end if;

  return query
  with members as (
    select membership.volunteer_profile_id
    from public.volunteer_department_memberships membership
    join public.volunteer_profiles profile on profile.id = membership.volunteer_profile_id
    where membership.department_id = v_event.department_id
      and membership.membership_status = 'approved'
      and profile.account_status = 'approved'
      and profile.archived_at is null
  ),
  current_rows as (
    select record.volunteer_profile_id, record.attendance_status
    from public.volunteer_attendance_records record
    where record.attendance_event_id = v_event.id
  ),
  history as (
    select profile.id, profile.full_name,
      count(*) filter (where record.attendance_status = 'present')::numeric as present_total,
      count(*) filter (where record.attendance_status in ('present', 'absent'))::numeric as marked_total
    from public.volunteer_attendance_records record
    join public.volunteer_department_attendance_events attendance_event on attendance_event.id = record.attendance_event_id
    join public.volunteer_profiles profile on profile.id = record.volunteer_profile_id
    where attendance_event.department_id = v_event.department_id
    group by profile.id, profile.full_name
  ),
  ranked as (
    select id, full_name, present_total / nullif(marked_total, 0) as presence_rate, marked_total
    from history where marked_total > 0
  )
  select
    (select count(*) from members)::bigint,
    (select count(*) from current_rows where attendance_status = 'present')::bigint,
    (select count(*) from current_rows where attendance_status = 'absent')::bigint,
    greatest((select count(*) from members) - (select count(*) from current_rows where attendance_status in ('present', 'absent')), 0)::bigint,
    (select full_name from ranked order by presence_rate desc, marked_total desc, full_name limit 1),
    (select id from ranked order by presence_rate desc, marked_total desc, full_name limit 1),
    (select full_name from ranked order by presence_rate asc, marked_total desc, full_name limit 1),
    (select id from ranked order by presence_rate asc, marked_total desc, full_name limit 1);
end;
$$;

create or replace function public.create_missing_event(name text, date date)
returns table(event_id uuid)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_department_id uuid := public.volunteer_department_id();
begin
  if v_department_id is null then
    raise exception 'Volunteer Department is not configured' using errcode = 'P0002';
  end if;

  return query
  select created.attendance_event_id
  from public.create_volunteer_attendance_event(
    v_department_id, name, coalesce(date, current_date), 'meeting', null, null
  ) created;
end;
$$;

-- Member history now reads only the canonical source, preventing double counting.
create or replace function public.get_my_member_attendance_history(p_limit integer default 20)
returns table(
  record_id uuid,
  activity_name text,
  activity_date date,
  attendance_type text,
  attendance_status text,
  remarks text
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    record.id,
    attendance_event.title,
    attendance_event.event_date,
    attendance_event.event_kind,
    record.attendance_status,
    record.remarks
  from public.volunteer_attendance_records record
  join public.volunteer_department_attendance_events attendance_event
    on attendance_event.id = record.attendance_event_id
  where record.volunteer_profile_id = public.current_volunteer_profile_id()
  order by attendance_event.event_date desc, attendance_event.title
  limit greatest(1, least(coalesce(p_limit, 20), 100));
$$;

-- Canonical RLS policies use the capability resolver and event scope.
drop policy if exists "Scoped staff can read attendance events" on public.volunteer_department_attendance_events;
create policy "Scoped staff can read attendance events"
on public.volunteer_department_attendance_events for select to authenticated
using (public.can_view_attendance_event(id));

drop policy if exists "Scoped staff can read attendance records" on public.volunteer_attendance_records;
create policy "Scoped staff can read attendance records"
on public.volunteer_attendance_records for select to authenticated
using (public.can_view_attendance_event(attendance_event_id));

drop policy if exists "Scoped staff can read booth attendance" on public.volunteer_booth_attendance_records;
create policy "Scoped staff can read booth attendance"
on public.volunteer_booth_attendance_records for select to authenticated
using (
  exists (
    select 1 from public.volunteer_attendance_records record
    where record.id = attendance_record_id
      and public.can_view_attendance_event(record.attendance_event_id)
  )
);

revoke all on function public.can_view_attendance_department(uuid) from anon, public;
revoke all on function public.can_manage_attendance_department(uuid) from anon, public;
revoke all on function public.can_report_attendance_department(uuid) from anon, public;
revoke all on function public.can_correct_attendance_department(uuid) from anon, public;
revoke all on function public.can_view_attendance_event(uuid) from anon, public;
revoke all on function public.can_manage_attendance_event(uuid) from anon, public;
revoke all on function public.can_correct_attendance_event(uuid) from anon, public;
revoke all on function public.backfill_legacy_volunteer_attendance() from anon, authenticated, public;
revoke all on function public.fetch_canonical_attendance_events() from anon, public;

grant execute on function public.can_view_attendance_department(uuid) to authenticated;
grant execute on function public.can_manage_attendance_department(uuid) to authenticated;
grant execute on function public.can_report_attendance_department(uuid) to authenticated;
grant execute on function public.can_correct_attendance_department(uuid) to authenticated;
grant execute on function public.can_view_attendance_event(uuid) to authenticated;
grant execute on function public.can_manage_attendance_event(uuid) to authenticated;
grant execute on function public.can_correct_attendance_event(uuid) to authenticated;
grant execute on function public.fetch_canonical_attendance_events() to authenticated;

select public.write_club_audit_log(
  'attendance.phase5_canonical_source_ready',
  'attendance',
  null,
  null,
  jsonb_build_object(
    'canonical_events', 'volunteer_department_attendance_events',
    'canonical_records', 'volunteer_attendance_records',
    'legacy_tables_retained', true,
    'capability_authorization', true
  )
);
