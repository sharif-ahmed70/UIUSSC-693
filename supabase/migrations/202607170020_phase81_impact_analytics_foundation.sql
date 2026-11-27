-- Phase 8.1: UIUSSC impact analytics data foundation.
-- Existing events, attendance, task, assignment, KPI, and audit systems remain authoritative.

insert into public.system_permissions (
  permission_key, module_key, name, description, risk_level,
  supports_global_scope, supports_department_scope, supports_event_scope, supports_record_scope
)
values
  ('impact.view', 'impact', 'View impact records', 'View internal event impact records and impact reporting aggregates.', 'normal', true, false, true, false),
  ('impact.manage', 'impact', 'Manage impact records', 'Create, edit, and submit draft event impact records.', 'elevated', true, false, true, true),
  ('impact.verify', 'impact', 'Verify impact records', 'Verify, reject, and publish submitted event impact records.', 'sensitive', true, false, true, true)
on conflict (permission_key) do update set
  module_key = excluded.module_key,
  name = excluded.name,
  description = excluded.description,
  risk_level = excluded.risk_level,
  supports_global_scope = excluded.supports_global_scope,
  supports_department_scope = excluded.supports_department_scope,
  supports_event_scope = excluded.supports_event_scope,
  supports_record_scope = excluded.supports_record_scope,
  is_active = true,
  updated_at = now();

insert into public.club_position_permission_policies (
  club_position_slug, permission_id, effect, scope_rule,
  requires_approval, approval_policy_key
)
select position.slug, permission.id, 'allow', 'global', false, null
from public.club_positions position
cross join public.system_permissions permission
where position.is_core_panel = true
  and position.status = 'active'
  and position.archived_at is null
  and permission.permission_key in ('impact.view', 'impact.manage', 'impact.verify')
on conflict (club_position_slug, permission_id, scope_rule) where is_active = true
do update set
  effect = 'allow',
  requires_approval = false,
  approval_policy_key = null,
  is_active = true,
  updated_at = now();

create or replace function public.can_access_impact(p_permission_key text, p_event_id uuid default null)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p_permission_key in ('impact.view', 'impact.manage', 'impact.verify')
    and public.is_active_approved_volunteer()
    and (
      public.has_effective_permission(p_permission_key, 'global', null)
      or (p_event_id is not null and public.has_effective_permission(p_permission_key, 'event', p_event_id))
    )
$$;

create table if not exists public.impact_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text,
  created_at timestamptz not null default now(),
  constraint impact_categories_name_check check (length(btrim(name)) between 2 and 100)
);

create unique index if not exists impact_categories_name_unique_idx
on public.impact_categories (lower(btrim(name)));

insert into public.impact_categories (name, description)
values
  ('Blood Donation', 'Blood donation, emergency blood support, and health assistance.'),
  ('Education Support', 'Learning support, educational resources, and student development.'),
  ('Elderly Care', 'Support and companionship for elderly community members.'),
  ('Food Distribution', 'Food assistance and essential supply distribution.'),
  ('Disaster Response', 'Emergency relief, recovery support, and disaster preparedness.'),
  ('Environmental Activities', 'Environmental awareness, clean-up, and climate action.')
on conflict do nothing;

create table if not exists public.sdg_goals (
  id uuid primary key default gen_random_uuid(),
  goal_number integer not null unique,
  name text not null,
  description text,
  created_at timestamptz not null default now(),
  constraint sdg_goals_number_check check (goal_number between 1 and 17),
  constraint sdg_goals_name_check check (length(btrim(name)) between 2 and 120)
);

insert into public.sdg_goals (goal_number, name, description)
values
  (1, 'No Poverty', 'End poverty in all its forms everywhere.'),
  (3, 'Good Health and Well-being', 'Ensure healthy lives and promote well-being for all.'),
  (4, 'Quality Education', 'Ensure inclusive and equitable quality education.'),
  (10, 'Reduced Inequalities', 'Reduce inequality within and among communities.'),
  (13, 'Climate Action', 'Take action to combat climate change and its impacts.')
on conflict (goal_number) do update set name = excluded.name, description = excluded.description;

create table if not exists public.event_impact_records (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null unique references public.events(id) on delete restrict,
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  verified_by uuid references public.volunteer_profiles(id) on delete set null,
  participant_count integer not null default 0,
  volunteer_count integer not null default 0,
  volunteer_hours numeric(12,2) not null default 0,
  beneficiary_count integer not null default 0,
  direct_beneficiary_count integer not null default 0,
  indirect_beneficiary_count integer not null default 0,
  budget_used numeric(14,2) not null default 0,
  donation_amount numeric(14,2) not null default 0,
  impact_summary text,
  success_notes text,
  challenges text,
  status text not null default 'draft',
  submitted_by uuid references public.volunteer_profiles(id) on delete set null,
  submitted_at timestamptz,
  verified_at timestamptz,
  published_by uuid references public.volunteer_profiles(id) on delete set null,
  published_at timestamptz,
  rejection_reason text,
  rejected_by uuid references public.volunteer_profiles(id) on delete set null,
  rejected_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint event_impact_records_status_check check (status in ('draft', 'submitted', 'verified', 'published')),
  constraint event_impact_records_counts_check check (
    participant_count >= 0 and volunteer_count >= 0 and participant_count >= volunteer_count
    and beneficiary_count >= 0 and direct_beneficiary_count >= 0 and indirect_beneficiary_count >= 0
    and beneficiary_count >= direct_beneficiary_count + indirect_beneficiary_count
  ),
  constraint event_impact_records_financial_check check (budget_used >= 0 and donation_amount >= 0),
  constraint event_impact_records_hours_check check (volunteer_hours >= 0),
  constraint event_impact_records_summary_check check (impact_summary is null or length(btrim(impact_summary)) between 10 and 5000),
  constraint event_impact_records_submitted_check check (
    status = 'draft' or (submitted_by is not null and submitted_at is not null)
  ),
  constraint event_impact_records_verified_check check (
    status not in ('verified', 'published') or (verified_by is not null and verified_at is not null)
  ),
  constraint event_impact_records_published_check check (
    status <> 'published' or (published_by is not null and published_at is not null)
  )
);

create index if not exists event_impact_records_status_idx
on public.event_impact_records (status, updated_at desc);

create table if not exists public.event_impact_categories (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete restrict,
  category_id uuid not null references public.impact_categories(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (event_id, category_id)
);

create table if not exists public.event_sdg_mappings (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete restrict,
  sdg_id uuid not null references public.sdg_goals(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (event_id, sdg_id)
);

create index if not exists event_impact_categories_category_idx on public.event_impact_categories (category_id, event_id);
create index if not exists event_sdg_mappings_sdg_idx on public.event_sdg_mappings (sdg_id, event_id);

drop trigger if exists set_event_impact_records_updated_at on public.event_impact_records;
create trigger set_event_impact_records_updated_at
before update on public.event_impact_records
for each row execute function public.set_updated_at();

create or replace function public.guard_event_impact_record_update()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if old.status in ('verified', 'published') then
    if current_setting('uiussc.impact_lifecycle_action', true) not in ('publish') then
      raise exception 'Verified impact records require the controlled correction workflow' using errcode = '55000';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_event_impact_record_update on public.event_impact_records;
create trigger guard_event_impact_record_update
before update on public.event_impact_records
for each row execute function public.guard_event_impact_record_update();

alter table public.impact_categories enable row level security;
alter table public.sdg_goals enable row level security;
alter table public.event_impact_records enable row level security;
alter table public.event_impact_categories enable row level security;
alter table public.event_sdg_mappings enable row level security;

create policy "Authorized users can read impact categories" on public.impact_categories
for select to authenticated using (public.can_access_impact('impact.view', null));
create policy "Authorized users can read SDG goals" on public.sdg_goals
for select to authenticated using (public.can_access_impact('impact.view', null));
create policy "Authorized users can read event impact records" on public.event_impact_records
for select to authenticated using (public.can_access_impact('impact.view', event_id));
create policy "Authorized users can read event impact categories" on public.event_impact_categories
for select to authenticated using (public.can_access_impact('impact.view', event_id));
create policy "Authorized users can read event SDG mappings" on public.event_sdg_mappings
for select to authenticated using (public.can_access_impact('impact.view', event_id));

-- All writes go through audited lifecycle RPCs.
revoke insert, update, delete on public.event_impact_records from authenticated;
revoke insert, update, delete on public.event_impact_categories from authenticated;
revoke insert, update, delete on public.event_sdg_mappings from authenticated;

create or replace function public.save_event_impact_record(
  p_event_id uuid,
  p_participant_count integer,
  p_volunteer_count integer,
  p_volunteer_hours numeric,
  p_beneficiary_count integer,
  p_direct_beneficiary_count integer,
  p_indirect_beneficiary_count integer,
  p_budget_used numeric,
  p_donation_amount numeric,
  p_impact_summary text,
  p_success_notes text default null,
  p_challenges text default null,
  p_category_ids uuid[] default '{}'::uuid[],
  p_sdg_ids uuid[] default '{}'::uuid[]
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_record public.event_impact_records%rowtype;
  v_action text;
begin
  if v_actor is null or not public.can_access_impact('impact.manage', p_event_id) then
    raise exception 'Not authorized to manage impact records' using errcode = '42501';
  end if;
  if not exists (select 1 from public.events where id = p_event_id and status not in ('cancelled', 'archived')) then
    raise exception 'Event is not available for impact reporting' using errcode = '22023';
  end if;
  if p_participant_count < 0 or p_volunteer_count < 0 or p_participant_count < p_volunteer_count then
    raise exception 'Participant count must be greater than or equal to volunteer count' using errcode = '22023';
  end if;
  if least(p_beneficiary_count, p_direct_beneficiary_count, p_indirect_beneficiary_count) < 0
     or p_beneficiary_count < p_direct_beneficiary_count + p_indirect_beneficiary_count then
    raise exception 'Beneficiary totals are invalid' using errcode = '22023';
  end if;
  if p_volunteer_hours < 0 or p_budget_used < 0 or p_donation_amount < 0 then
    raise exception 'Hours and financial values cannot be negative' using errcode = '22023';
  end if;
  if length(btrim(coalesce(p_impact_summary, ''))) < 10 then
    raise exception 'Impact summary must contain at least 10 characters' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(p_category_ids, '{}'::uuid[])) value where not exists (select 1 from public.impact_categories c where c.id = value))
     or exists (select 1 from unnest(coalesce(p_sdg_ids, '{}'::uuid[])) value where not exists (select 1 from public.sdg_goals s where s.id = value)) then
    raise exception 'Impact category or SDG selection is invalid' using errcode = '22023';
  end if;

  select * into v_record from public.event_impact_records where event_id = p_event_id for update;
  if found and v_record.status <> 'draft' then
    raise exception 'Only draft impact records can be edited' using errcode = '55000';
  end if;

  if v_record.id is null then
    insert into public.event_impact_records (
      event_id, created_by, participant_count, volunteer_count, volunteer_hours,
      beneficiary_count, direct_beneficiary_count, indirect_beneficiary_count,
      budget_used, donation_amount, impact_summary, success_notes, challenges
    ) values (
      p_event_id, v_actor, p_participant_count, p_volunteer_count, p_volunteer_hours,
      p_beneficiary_count, p_direct_beneficiary_count, p_indirect_beneficiary_count,
      p_budget_used, p_donation_amount, btrim(p_impact_summary), nullif(btrim(p_success_notes), ''), nullif(btrim(p_challenges), '')
    ) returning * into v_record;
    v_action := 'IMPACT_RECORD_CREATED';
  else
    update public.event_impact_records set
      participant_count = p_participant_count,
      volunteer_count = p_volunteer_count,
      volunteer_hours = p_volunteer_hours,
      beneficiary_count = p_beneficiary_count,
      direct_beneficiary_count = p_direct_beneficiary_count,
      indirect_beneficiary_count = p_indirect_beneficiary_count,
      budget_used = p_budget_used,
      donation_amount = p_donation_amount,
      impact_summary = btrim(p_impact_summary),
      success_notes = nullif(btrim(p_success_notes), ''),
      challenges = nullif(btrim(p_challenges), ''),
      rejection_reason = null, rejected_by = null, rejected_at = null
    where id = v_record.id returning * into v_record;
    v_action := 'IMPACT_RECORD_EDITED';
  end if;

  delete from public.event_impact_categories where event_id = p_event_id;
  insert into public.event_impact_categories (event_id, category_id)
  select p_event_id, value from (select distinct unnest(coalesce(p_category_ids, '{}'::uuid[])) value) selected;
  delete from public.event_sdg_mappings where event_id = p_event_id;
  insert into public.event_sdg_mappings (event_id, sdg_id)
  select p_event_id, value from (select distinct unnest(coalesce(p_sdg_ids, '{}'::uuid[])) value) selected;

  perform public.write_club_audit_log(v_action, 'event_impact_record', v_record.id, null,
    jsonb_build_object('event_id', p_event_id, 'status', v_record.status));
  return v_record.id;
end;
$$;

create or replace function public.submit_event_impact_record(p_impact_record_id uuid)
returns text
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.manage', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_record.status <> 'draft' then raise exception 'Only draft records can be submitted' using errcode = '55000'; end if;
  if length(btrim(coalesce(v_record.impact_summary, ''))) < 10 then raise exception 'Impact summary is required' using errcode = '22023'; end if;
  update public.event_impact_records set status = 'submitted', submitted_by = v_actor, submitted_at = now() where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_SUBMITTED', 'event_impact_record', p_impact_record_id, null, jsonb_build_object('event_id', v_record.event_id));
  return 'submitted';
end;
$$;

create or replace function public.verify_event_impact_record(p_impact_record_id uuid)
returns text
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_actor = v_record.created_by then raise exception 'Impact records cannot be self-verified' using errcode = '42501'; end if;
  if v_record.status <> 'submitted' then raise exception 'Only submitted records can be verified' using errcode = '55000'; end if;
  update public.event_impact_records set status = 'verified', verified_by = v_actor, verified_at = now() where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_VERIFIED', 'event_impact_record', p_impact_record_id, null, jsonb_build_object('event_id', v_record.event_id));
  return 'verified';
end;
$$;

create or replace function public.reject_event_impact_record(p_impact_record_id uuid, p_reason text)
returns text
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_record.status <> 'submitted' then raise exception 'Only submitted records can be rejected' using errcode = '55000'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'Rejection reason must contain at least 5 characters' using errcode = '22023'; end if;
  update public.event_impact_records set status = 'draft', rejection_reason = btrim(p_reason), rejected_by = v_actor, rejected_at = now(), submitted_by = null, submitted_at = null where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_REJECTED', 'event_impact_record', p_impact_record_id, null, jsonb_build_object('event_id', v_record.event_id, 'reason', btrim(p_reason)));
  return 'draft';
end;
$$;

create or replace function public.publish_event_impact_record(p_impact_record_id uuid)
returns text
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_record.status <> 'verified' then raise exception 'Only verified records can be published' using errcode = '55000'; end if;
  perform set_config('uiussc.impact_lifecycle_action', 'publish', true);
  update public.event_impact_records set status = 'published', published_by = v_actor, published_at = now() where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_PUBLISHED', 'event_impact_record', p_impact_record_id, null, jsonb_build_object('event_id', v_record.event_id));
  return 'published';
end;
$$;

-- Read-only contribution layer. Canonical attendance and task/assignment sources are aggregated, never copied.
create or replace function public.get_event_volunteer_contribution(p_event_id uuid default null)
returns table(
  event_id uuid, event_title text, department_id uuid, department_name text,
  volunteer_count bigint, attendance_hours numeric, duty_hours numeric,
  volunteer_hours numeric, completed_tasks bigint
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  with authorized_events as (
    select event.id, event.title
    from public.events event
    where (p_event_id is null or event.id = p_event_id)
      and public.can_access_impact('impact.view', event.id)
  ), volunteer_sources as (
    select attendance_event.event_id, record.department_id, record.volunteer_profile_id
    from public.volunteer_attendance_records record
    join public.volunteer_department_attendance_events attendance_event on attendance_event.id = record.attendance_event_id
    join authorized_events event on event.id = attendance_event.event_id
    where record.attendance_status = 'present'
    union
    select assignment.event_id, assignment.department_id, assignment.volunteer_profile_id
    from public.event_volunteer_assignments assignment join authorized_events event on event.id = assignment.event_id
    where assignment.status <> 'cancelled'
    union
    select task.event_id, task.department_id, assignee.volunteer_profile_id
    from public.event_task_assignees assignee
    join public.event_department_tasks task on task.id = assignee.task_id
    join authorized_events event on event.id = task.event_id
    where assignee.assignment_status <> 'revoked'
  ), attendance as (
    select attendance_event.event_id, record.department_id,
      sum(case
        when attendance_event.event_kind = 'booth' and booth.starts_at is not null and booth.ends_at > booth.starts_at
          then extract(epoch from (booth.ends_at - booth.starts_at)) / 3600.0
        when event.start_time is not null and event.end_time is not null and event.end_time > event.start_time
          then extract(epoch from (event.end_time - event.start_time)) / 3600.0
        else 0 end) as hours
    from public.volunteer_attendance_records record
    join public.volunteer_department_attendance_events attendance_event on attendance_event.id = record.attendance_event_id
    join authorized_events event_auth on event_auth.id = attendance_event.event_id
    join public.events event on event.id = attendance_event.event_id
    left join public.volunteer_booth_attendance_records booth on booth.attendance_record_id = record.id and booth.attendance_status = 'present'
    where record.attendance_status = 'present'
    group by attendance_event.event_id, record.department_id
  ), duties as (
    select assignment.event_id, assignment.department_id,
      sum(case when assignment.start_time is not null and assignment.end_time > assignment.start_time
        then extract(epoch from (assignment.end_time - assignment.start_time)) / 3600.0 else 0 end) as hours
    from public.event_volunteer_assignments assignment join authorized_events event on event.id = assignment.event_id
    where assignment.status <> 'cancelled'
    group by assignment.event_id, assignment.department_id
  ), tasks as (
    select task.event_id, task.department_id, count(*) as completed_count
    from public.event_department_tasks task join authorized_events event on event.id = task.event_id
    where task.task_status = 'completed'
    group by task.event_id, task.department_id
  ), departments as (
    select event_id, department_id from volunteer_sources
    union select event_id, department_id from attendance
    union select event_id, department_id from duties
    union select event_id, department_id from tasks
  )
  select event.id, event.title, departments.department_id, department.name,
    count(distinct volunteers.volunteer_profile_id),
    round(coalesce(attendance.hours, 0)::numeric, 2),
    round(coalesce(duties.hours, 0)::numeric, 2),
    round((coalesce(attendance.hours, 0) + coalesce(duties.hours, 0))::numeric, 2),
    coalesce(tasks.completed_count, 0)
  from authorized_events event
  join departments on departments.event_id = event.id
  join public.club_departments department on department.id = departments.department_id
  left join volunteer_sources volunteers on volunteers.event_id = event.id and volunteers.department_id = departments.department_id
  left join attendance on attendance.event_id = event.id and attendance.department_id = departments.department_id
  left join duties on duties.event_id = event.id and duties.department_id = departments.department_id
  left join tasks on tasks.event_id = event.id and tasks.department_id = departments.department_id
  group by event.id, event.title, departments.department_id, department.name, attendance.hours, duties.hours, tasks.completed_count
  order by event.title, department.name
$$;

create or replace function public.get_annual_impact_summary(p_year integer)
returns table(total_events bigint, total_volunteers bigint, total_volunteer_hours numeric, total_beneficiaries bigint)
language sql stable security definer set search_path = public, auth, pg_temp as $$
  with records as (
    select record.* from public.event_impact_records record join public.events event on event.id = record.event_id
    where extract(year from event.event_date)::integer = p_year
      and record.status in ('verified', 'published')
      and public.can_access_impact('impact.view', record.event_id)
  ), volunteers as (
    select distinct attendance_event.event_id, attendance.volunteer_profile_id
    from public.volunteer_attendance_records attendance
    join public.volunteer_department_attendance_events attendance_event on attendance_event.id = attendance.attendance_event_id
    join records on records.event_id = attendance_event.event_id where attendance.attendance_status = 'present'
    union
    select distinct assignment.event_id, assignment.volunteer_profile_id
    from public.event_volunteer_assignments assignment join records on records.event_id = assignment.event_id where assignment.status <> 'cancelled'
  )
  select
    (select count(distinct records.event_id) from records),
    (select count(distinct volunteers.volunteer_profile_id) from volunteers),
    (select round(coalesce(sum(records.volunteer_hours), 0)::numeric, 2) from records),
    (select coalesce(sum(records.beneficiary_count), 0)::bigint from records)
$$;

create or replace function public.get_department_impact_contribution(p_year integer default null)
returns table(department_id uuid, department_name text, events_supported bigint, volunteer_hours numeric, completed_tasks bigint)
language sql stable security definer set search_path = public, auth, pg_temp as $$
  select contribution.department_id, contribution.department_name,
    count(distinct contribution.event_id), round(sum(contribution.volunteer_hours), 2), sum(contribution.completed_tasks)
  from public.get_event_volunteer_contribution(null) contribution
  join public.events event on event.id = contribution.event_id
  where p_year is null or extract(year from event.event_date)::integer = p_year
  group by contribution.department_id, contribution.department_name
  order by contribution.department_name
$$;

revoke all on function public.can_access_impact(text, uuid) from anon, public;
revoke all on function public.save_event_impact_record(uuid, integer, integer, numeric, integer, integer, integer, numeric, numeric, text, text, text, uuid[], uuid[]) from anon, public;
revoke all on function public.submit_event_impact_record(uuid) from anon, public;
revoke all on function public.verify_event_impact_record(uuid) from anon, public;
revoke all on function public.reject_event_impact_record(uuid, text) from anon, public;
revoke all on function public.publish_event_impact_record(uuid) from anon, public;
revoke all on function public.get_event_volunteer_contribution(uuid) from anon, public;
revoke all on function public.get_annual_impact_summary(integer) from anon, public;
revoke all on function public.get_department_impact_contribution(integer) from anon, public;

grant execute on function public.can_access_impact(text, uuid) to authenticated;
grant execute on function public.save_event_impact_record(uuid, integer, integer, numeric, integer, integer, integer, numeric, numeric, text, text, text, uuid[], uuid[]) to authenticated;
grant execute on function public.submit_event_impact_record(uuid) to authenticated;
grant execute on function public.verify_event_impact_record(uuid) to authenticated;
grant execute on function public.reject_event_impact_record(uuid, text) to authenticated;
grant execute on function public.publish_event_impact_record(uuid) to authenticated;
grant execute on function public.get_event_volunteer_contribution(uuid) to authenticated;
grant execute on function public.get_annual_impact_summary(integer) to authenticated;
grant execute on function public.get_department_impact_contribution(integer) to authenticated;

revoke all on function public.guard_event_impact_record_update() from anon, authenticated, public;

