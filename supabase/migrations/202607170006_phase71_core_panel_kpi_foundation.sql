-- Phase 7.1: Core Panel-only KPI and performance evaluation foundation.
-- Existing attendance, task, responsibility, identity, and permission models remain authoritative.

insert into public.system_permissions (
  permission_key, module_key, name, description, risk_level,
  supports_global_scope, supports_department_scope, supports_event_scope, supports_record_scope
)
values
  ('performance.view', 'performance', 'View performance evaluations', 'View internal KPI periods, raw metrics, scores, grades, and review notes.', 'sensitive', true, false, false, false),
  ('performance.review', 'performance', 'Review member performance', 'Record contribution reviews and internal performance notes.', 'sensitive', true, false, false, false),
  ('performance.manage', 'performance', 'Manage performance evaluations', 'Create KPI periods and calculate member KPI snapshots.', 'elevated', true, false, false, false)
on conflict (permission_key) do update set
  module_key = excluded.module_key,
  name = excluded.name,
  description = excluded.description,
  risk_level = excluded.risk_level,
  supports_global_scope = excluded.supports_global_scope,
  supports_department_scope = excluded.supports_department_scope,
  supports_event_scope = excluded.supports_event_scope,
  supports_record_scope = excluded.supports_record_scope,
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
  and permission.permission_key in ('performance.view', 'performance.review', 'performance.manage')
on conflict (club_position_slug, permission_id, scope_rule) where is_active = true
do update set
  effect = 'allow',
  requires_approval = false,
  approval_policy_key = null,
  is_active = true,
  updated_at = now();

create or replace function public.is_active_core_panel_member()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.volunteer_profiles profile
    join public.volunteer_club_positions assignment
      on assignment.volunteer_profile_id = profile.id
    join public.club_positions position
      on position.id = assignment.club_position_id
    where profile.id = public.current_volunteer_profile_id()
      and profile.account_status = 'approved'
      and profile.onboarding_status = 'approved'
      and profile.archived_at is null
      and assignment.status = 'active'
      and assignment.term_start <= current_date
      and (assignment.term_end is null or assignment.term_end >= current_date)
      and position.is_core_panel = true
      and position.status = 'active'
      and position.archived_at is null
  )
$$;

create or replace function public.can_access_performance(p_permission_key text)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p_permission_key in ('performance.view', 'performance.review', 'performance.manage')
    and public.is_active_core_panel_member()
    and public.has_effective_permission(p_permission_key, 'global', null)
$$;

create table if not exists public.kpi_evaluation_periods (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  start_date date not null,
  end_date date not null,
  status text not null default 'draft',
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint kpi_evaluation_periods_name_check check (length(btrim(name)) between 3 and 120),
  constraint kpi_evaluation_periods_dates_check check (end_date >= start_date),
  constraint kpi_evaluation_periods_status_check check (status in ('draft', 'active', 'closed', 'archived')),
  unique (name, start_date, end_date)
);

create table if not exists public.member_kpi_evaluations (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  period_id uuid not null references public.kpi_evaluation_periods(id) on delete restrict,

  total_required_sessions integer not null default 0,
  attended_sessions integer not null default 0,
  attendance_percentage numeric(5,2) not null default 0,
  attendance_score numeric(5,2) not null default 0,

  assigned_tasks integer not null default 0,
  completed_tasks integer not null default 0,
  on_time_tasks integer not null default 0,
  delayed_tasks integer not null default 0,
  approved_submissions integer not null default 0,
  revision_requests integer not null default 0,
  rejected_submissions integer not null default 0,
  task_completion_score numeric(5,2) not null default 0,
  deadline_score numeric(5,2) not null default 0,
  quality_score numeric(5,2) not null default 0,
  task_score numeric(5,2) not null default 0,

  accepted_responsibilities integer not null default 0,
  completed_responsibilities integer not null default 0,
  missed_responsibilities integer not null default 0,
  additional_contributions integer not null default 0,
  contribution_score numeric(5,2) not null default 0,

  final_score numeric(5,2) not null default 0,
  grade text not null,
  calculated_at timestamptz not null default now(),
  calculated_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint member_kpi_evaluations_nonnegative_check check (
    total_required_sessions >= 0 and attended_sessions >= 0
    and assigned_tasks >= 0 and completed_tasks >= 0
    and on_time_tasks >= 0 and delayed_tasks >= 0
    and approved_submissions >= 0 and revision_requests >= 0 and rejected_submissions >= 0
    and accepted_responsibilities >= 0 and completed_responsibilities >= 0
    and missed_responsibilities >= 0 and additional_contributions >= 0
  ),
  constraint member_kpi_evaluations_percentage_check check (
    attendance_percentage between 0 and 100
    and task_completion_score between 0 and 100
    and deadline_score between 0 and 100
    and quality_score between 0 and 100
  ),
  constraint member_kpi_evaluations_weighted_score_check check (
    attendance_score between 0 and 40
    and task_score between 0 and 40
    and contribution_score between 0 and 20
    and final_score between 0 and 100
  ),
  constraint member_kpi_evaluations_grade_check check (
    grade in ('Outstanding', 'Excellent', 'Good', 'Needs Improvement', 'Performance Concern')
  ),
  unique (profile_id, period_id)
);

create table if not exists public.kpi_review_notes (
  id uuid primary key default gen_random_uuid(),
  evaluation_id uuid not null references public.member_kpi_evaluations(id) on delete cascade,
  reviewer_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  comment text not null,
  created_at timestamptz not null default now(),
  constraint kpi_review_notes_comment_check check (length(btrim(comment)) between 3 and 2000)
);

create table if not exists public.kpi_contribution_reviews (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  period_id uuid not null references public.kpi_evaluation_periods(id) on delete restrict,
  reviewer_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  leadership_score smallint not null,
  teamwork_score smallint not null,
  initiative_score smallint not null,
  problem_solving_score smallint not null,
  reason text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint kpi_contribution_reviews_scores_check check (
    leadership_score between 1 and 5
    and teamwork_score between 1 and 5
    and initiative_score between 1 and 5
    and problem_solving_score between 1 and 5
  ),
  constraint kpi_contribution_reviews_reason_check check (length(btrim(reason)) between 3 and 2000),
  unique (profile_id, period_id, reviewer_id)
);

create index if not exists member_kpi_evaluations_period_score_idx
  on public.member_kpi_evaluations (period_id, final_score desc);
create index if not exists member_kpi_evaluations_profile_idx
  on public.member_kpi_evaluations (profile_id, calculated_at desc);
create index if not exists kpi_review_notes_evaluation_idx
  on public.kpi_review_notes (evaluation_id, created_at desc);
create index if not exists kpi_contribution_reviews_period_profile_idx
  on public.kpi_contribution_reviews (period_id, profile_id);

drop trigger if exists set_kpi_evaluation_periods_updated_at on public.kpi_evaluation_periods;
create trigger set_kpi_evaluation_periods_updated_at
before update on public.kpi_evaluation_periods
for each row execute function public.set_updated_at();

drop trigger if exists set_member_kpi_evaluations_updated_at on public.member_kpi_evaluations;
create trigger set_member_kpi_evaluations_updated_at
before update on public.member_kpi_evaluations
for each row execute function public.set_updated_at();

drop trigger if exists set_kpi_contribution_reviews_updated_at on public.kpi_contribution_reviews;
create trigger set_kpi_contribution_reviews_updated_at
before update on public.kpi_contribution_reviews
for each row execute function public.set_updated_at();

alter table public.kpi_evaluation_periods enable row level security;
alter table public.member_kpi_evaluations enable row level security;
alter table public.kpi_review_notes enable row level security;
alter table public.kpi_contribution_reviews enable row level security;

revoke all on public.kpi_evaluation_periods from anon, authenticated;
revoke all on public.member_kpi_evaluations from anon, authenticated;
revoke all on public.kpi_review_notes from anon, authenticated;
revoke all on public.kpi_contribution_reviews from anon, authenticated;
grant select on public.kpi_evaluation_periods to authenticated;
grant select on public.member_kpi_evaluations to authenticated;
grant select on public.kpi_review_notes to authenticated;
grant select on public.kpi_contribution_reviews to authenticated;

create policy kpi_evaluation_periods_core_panel_select
on public.kpi_evaluation_periods for select to authenticated
using (public.can_access_performance('performance.view'));

create policy member_kpi_evaluations_core_panel_select
on public.member_kpi_evaluations for select to authenticated
using (public.can_access_performance('performance.view'));

create policy kpi_review_notes_core_panel_select
on public.kpi_review_notes for select to authenticated
using (public.can_access_performance('performance.view'));

create policy kpi_contribution_reviews_core_panel_select
on public.kpi_contribution_reviews for select to authenticated
using (public.can_access_performance('performance.view'));

create or replace function public.create_kpi_evaluation_period(
  p_name text,
  p_start_date date,
  p_end_date date
)
returns table(period_id uuid, period_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_period public.kpi_evaluation_periods%rowtype;
begin
  if v_actor is null or not public.can_access_performance('performance.manage') then
    raise exception 'Not authorized to manage KPI periods' using errcode = '42501';
  end if;
  if nullif(btrim(coalesce(p_name, '')), '') is null or length(btrim(p_name)) < 3 then
    raise exception 'Evaluation period name is required' using errcode = '22023';
  end if;
  if p_start_date is null or p_end_date is null or p_end_date < p_start_date then
    raise exception 'A valid evaluation period is required' using errcode = '22023';
  end if;

  insert into public.kpi_evaluation_periods (name, start_date, end_date, status, created_by)
  values (btrim(p_name), p_start_date, p_end_date, 'draft', v_actor)
  returning * into v_period;

  perform public.write_club_audit_log(
    'KPI_PERIOD_CREATED', 'kpi_evaluation_period', v_period.id, null,
    jsonb_build_object('name', v_period.name, 'start_date', v_period.start_date, 'end_date', v_period.end_date)
  );
  return query select v_period.id, v_period.status;
end;
$$;

create or replace function public.upsert_kpi_contribution_review(
  p_profile_id uuid,
  p_period_id uuid,
  p_leadership_score integer,
  p_teamwork_score integer,
  p_initiative_score integer,
  p_problem_solving_score integer,
  p_reason text
)
returns table(review_id uuid, contribution_points numeric)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_review public.kpi_contribution_reviews%rowtype;
  v_previous jsonb;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to review performance' using errcode = '42501';
  end if;
  if p_profile_id = v_actor then
    raise exception 'Self-review is not allowed' using errcode = '42501';
  end if;
  if not exists (select 1 from public.volunteer_profiles where id = p_profile_id and archived_at is null) then
    raise exception 'Member profile not found' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.kpi_evaluation_periods where id = p_period_id and status in ('draft', 'active')) then
    raise exception 'Evaluation period is not open for review' using errcode = '22023';
  end if;
  if p_leadership_score not between 1 and 5
    or p_teamwork_score not between 1 and 5
    or p_initiative_score not between 1 and 5
    or p_problem_solving_score not between 1 and 5 then
    raise exception 'Contribution scores must be between 1 and 5' using errcode = '22023';
  end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'Contribution review reason is required' using errcode = '22023';
  end if;

  select jsonb_build_object(
    'leadership', leadership_score, 'teamwork', teamwork_score,
    'initiative', initiative_score, 'problem_solving', problem_solving_score,
    'reason', reason
  ) into v_previous
  from public.kpi_contribution_reviews
  where profile_id = p_profile_id and period_id = p_period_id and reviewer_id = v_actor;

  insert into public.kpi_contribution_reviews (
    profile_id, period_id, reviewer_id, leadership_score, teamwork_score,
    initiative_score, problem_solving_score, reason
  ) values (
    p_profile_id, p_period_id, v_actor, p_leadership_score, p_teamwork_score,
    p_initiative_score, p_problem_solving_score, btrim(p_reason)
  )
  on conflict (profile_id, period_id, reviewer_id)
  do update set
    leadership_score = excluded.leadership_score,
    teamwork_score = excluded.teamwork_score,
    initiative_score = excluded.initiative_score,
    problem_solving_score = excluded.problem_solving_score,
    reason = excluded.reason,
    updated_at = now()
  returning * into v_review;

  perform public.write_club_audit_log(
    'KPI_CONTRIBUTION_REVIEW_UPDATED', 'kpi_contribution_review', v_review.id, null,
    jsonb_build_object(
      'target_profile_id', p_profile_id, 'period_id', p_period_id,
      'previous', v_previous,
      'current', jsonb_build_object(
        'leadership', v_review.leadership_score, 'teamwork', v_review.teamwork_score,
        'initiative', v_review.initiative_score, 'problem_solving', v_review.problem_solving_score,
        'reason', v_review.reason
      )
    )
  );

  return query select v_review.id,
    round(((v_review.leadership_score + v_review.teamwork_score + v_review.initiative_score + v_review.problem_solving_score)::numeric / 20) * 20, 2);
end;
$$;

create or replace function public.calculate_member_kpi(
  p_profile_id uuid,
  p_period_id uuid
)
returns table(
  evaluation_id uuid,
  attendance_points numeric,
  task_points numeric,
  contribution_points numeric,
  final_score numeric,
  grade text
)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_period public.kpi_evaluation_periods%rowtype;
  v_evaluation public.member_kpi_evaluations%rowtype;
  v_required integer := 0;
  v_attended integer := 0;
  v_attendance_percentage numeric := 0;
  v_attendance_points numeric := 0;
  v_assigned integer := 0;
  v_completed integer := 0;
  v_on_time integer := 0;
  v_delayed integer := 0;
  v_approved integer := 0;
  v_revisions integer := 0;
  v_rejected integer := 0;
  v_completion_score numeric := 0;
  v_deadline_score numeric := 0;
  v_quality_score numeric := 0;
  v_task_points numeric := 0;
  v_accepted_responsibilities integer := 0;
  v_completed_responsibilities integer := 0;
  v_missed_responsibilities integer := 0;
  v_additional_contributions integer := 0;
  v_contribution_points numeric := 0;
  v_final numeric := 0;
  v_grade text;
begin
  if v_actor is null or not public.can_access_performance('performance.manage') then
    raise exception 'Not authorized to calculate KPI' using errcode = '42501';
  end if;
  select * into v_period from public.kpi_evaluation_periods where id = p_period_id for update;
  if not found or v_period.status not in ('draft', 'active') then
    raise exception 'Evaluation period is not open for calculation' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.volunteer_profiles
    where id = p_profile_id and account_status = 'approved' and archived_at is null
  ) then
    raise exception 'Approved member profile not found' using errcode = 'P0002';
  end if;

  with required_sessions as (
    select distinct attendance_event.id
    from public.volunteer_department_attendance_events attendance_event
    where attendance_event.event_date between v_period.start_date and v_period.end_date
      and attendance_event.archived_at is null
      and attendance_event.status <> 'archived'
      and (
        exists (
          select 1 from public.volunteer_attendance_records record
          where record.attendance_event_id = attendance_event.id
            and record.volunteer_profile_id = p_profile_id
        )
        or (
          attendance_event.event_kind = 'meeting'
          and exists (
            select 1 from public.volunteer_department_memberships membership
            where membership.volunteer_profile_id = p_profile_id
              and membership.department_id = attendance_event.department_id
              and coalesce(membership.approved_at::date, membership.requested_at::date) <= attendance_event.event_date
              and (membership.removed_at is null or membership.removed_at::date >= attendance_event.event_date)
              and (membership.suspended_at is null or membership.suspended_at::date >= attendance_event.event_date)
          )
        )
        or (
          attendance_event.event_kind = 'booth'
          and attendance_event.event_id is not null
          and exists (
            select 1 from public.event_volunteer_assignments assignment
            where assignment.event_id = attendance_event.event_id
              and assignment.department_id = attendance_event.department_id
              and assignment.volunteer_profile_id = p_profile_id
              and assignment.assignment_type = 'booth'
              and assignment.status <> 'cancelled'
          )
        )
      )
  )
  select count(*), count(*) filter (where record.attendance_status = 'present')
  into v_required, v_attended
  from required_sessions required
  left join public.volunteer_attendance_records record
    on record.attendance_event_id = required.id
   and record.volunteer_profile_id = p_profile_id;

  v_attendance_percentage := case when v_required = 0 then 0 else round(100.0 * v_attended / v_required, 2) end;
  v_attendance_points := round(v_attendance_percentage * 0.40, 2);

  select
    count(*),
    count(*) filter (where metric.completed_at is not null),
    count(*) filter (where metric.completed_at is not null and not metric.was_late),
    count(*) filter (where metric.completed_at is not null and metric.was_late),
    count(*) filter (where metric.approval_status = 'approved'),
    coalesce(sum(metric.revision_count), 0),
    coalesce(sum(metric.rejected_count), 0)
  into v_assigned, v_completed, v_on_time, v_delayed, v_approved, v_revisions, v_rejected
  from public.task_performance_metrics metric
  join public.events event on event.id = metric.event_id
  where metric.volunteer_profile_id = p_profile_id
    and metric.approval_status <> 'cancelled'
    and event.event_date between v_period.start_date and v_period.end_date;

  v_completion_score := case when v_assigned = 0 then 0 else round(100.0 * v_completed / v_assigned, 2) end;
  v_deadline_score := case when v_completed = 0 then 0 else round(100.0 * v_on_time / v_completed, 2) end;
  v_quality_score := case
    when (v_approved + v_revisions + v_rejected) = 0 then 0
    else round(100.0 * v_approved / (v_approved + v_revisions + v_rejected), 2)
  end;
  v_task_points := round((v_completion_score * 0.50 + v_deadline_score * 0.25 + v_quality_score * 0.25) * 0.40, 2);

  select
    count(*) filter (where assignee.accepted_at is not null or assignee.assignment_status in ('active', 'completed')),
    count(*) filter (where assignee.assignment_status = 'completed' or assignee.completed_at is not null),
    count(*) filter (
      where assignee.assignment_status = 'revoked'
        or (
          task.due_at is not null and task.due_at::date <= v_period.end_date
          and assignee.assignment_status in ('pending_acceptance', 'active')
          and assignee.completed_at is null
        )
    )
  into v_accepted_responsibilities, v_completed_responsibilities, v_missed_responsibilities
  from public.event_task_assignees assignee
  join public.event_department_tasks task on task.id = assignee.task_id
  join public.events event on event.id = task.event_id
  where assignee.volunteer_profile_id = p_profile_id
    and event.event_date between v_period.start_date and v_period.end_date;

  select count(*) into v_additional_contributions
  from public.event_volunteer_assignments assignment
  join public.events event on event.id = assignment.event_id
  where assignment.volunteer_profile_id = p_profile_id
    and assignment.status = 'completed'
    and event.event_date between v_period.start_date and v_period.end_date;

  select coalesce(round(avg(
    (review.leadership_score + review.teamwork_score + review.initiative_score + review.problem_solving_score)::numeric / 20 * 20
  ), 2), 0)
  into v_contribution_points
  from public.kpi_contribution_reviews review
  where review.profile_id = p_profile_id and review.period_id = p_period_id;

  v_final := round(least(100, greatest(0, v_attendance_points + v_task_points + v_contribution_points)), 2);
  v_grade := case
    when v_final >= 90 then 'Outstanding'
    when v_final >= 80 then 'Excellent'
    when v_final >= 70 then 'Good'
    when v_final >= 60 then 'Needs Improvement'
    else 'Performance Concern'
  end;

  insert into public.member_kpi_evaluations (
    profile_id, period_id,
    total_required_sessions, attended_sessions, attendance_percentage, attendance_score,
    assigned_tasks, completed_tasks, on_time_tasks, delayed_tasks,
    approved_submissions, revision_requests, rejected_submissions,
    task_completion_score, deadline_score, quality_score, task_score,
    accepted_responsibilities, completed_responsibilities, missed_responsibilities,
    additional_contributions, contribution_score, final_score, grade,
    calculated_at, calculated_by
  ) values (
    p_profile_id, p_period_id,
    v_required, v_attended, v_attendance_percentage, v_attendance_points,
    v_assigned, v_completed, v_on_time, v_delayed,
    v_approved, v_revisions, v_rejected,
    v_completion_score, v_deadline_score, v_quality_score, v_task_points,
    v_accepted_responsibilities, v_completed_responsibilities, v_missed_responsibilities,
    v_additional_contributions, v_contribution_points, v_final, v_grade,
    now(), v_actor
  )
  on conflict (profile_id, period_id)
  do update set
    total_required_sessions = excluded.total_required_sessions,
    attended_sessions = excluded.attended_sessions,
    attendance_percentage = excluded.attendance_percentage,
    attendance_score = excluded.attendance_score,
    assigned_tasks = excluded.assigned_tasks,
    completed_tasks = excluded.completed_tasks,
    on_time_tasks = excluded.on_time_tasks,
    delayed_tasks = excluded.delayed_tasks,
    approved_submissions = excluded.approved_submissions,
    revision_requests = excluded.revision_requests,
    rejected_submissions = excluded.rejected_submissions,
    task_completion_score = excluded.task_completion_score,
    deadline_score = excluded.deadline_score,
    quality_score = excluded.quality_score,
    task_score = excluded.task_score,
    accepted_responsibilities = excluded.accepted_responsibilities,
    completed_responsibilities = excluded.completed_responsibilities,
    missed_responsibilities = excluded.missed_responsibilities,
    additional_contributions = excluded.additional_contributions,
    contribution_score = excluded.contribution_score,
    final_score = excluded.final_score,
    grade = excluded.grade,
    calculated_at = now(),
    calculated_by = excluded.calculated_by,
    updated_at = now()
  returning * into v_evaluation;

  perform public.write_club_audit_log(
    'KPI_CALCULATED', 'member_kpi_evaluation', v_evaluation.id, null,
    jsonb_build_object(
      'target_profile_id', p_profile_id, 'period_id', p_period_id,
      'attendance_score', v_evaluation.attendance_score,
      'task_score', v_evaluation.task_score,
      'contribution_score', v_evaluation.contribution_score,
      'final_score', v_evaluation.final_score,
      'grade', v_evaluation.grade
    )
  );

  return query select v_evaluation.id, v_evaluation.attendance_score,
    v_evaluation.task_score, v_evaluation.contribution_score,
    v_evaluation.final_score, v_evaluation.grade;
end;
$$;

create or replace function public.add_kpi_review_note(
  p_evaluation_id uuid,
  p_comment text
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_note_id uuid;
  v_target uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to add performance notes' using errcode = '42501';
  end if;
  if length(btrim(coalesce(p_comment, ''))) < 3 then
    raise exception 'Review comment is required' using errcode = '22023';
  end if;
  select profile_id into v_target from public.member_kpi_evaluations where id = p_evaluation_id;
  if v_target is null then raise exception 'KPI evaluation not found' using errcode = 'P0002'; end if;

  insert into public.kpi_review_notes (evaluation_id, reviewer_id, comment)
  values (p_evaluation_id, v_actor, btrim(p_comment)) returning id into v_note_id;

  perform public.write_club_audit_log(
    'KPI_REVIEW_COMMENT_ADDED', 'kpi_review_note', v_note_id, null,
    jsonb_build_object('evaluation_id', p_evaluation_id, 'target_profile_id', v_target)
  );
  return v_note_id;
end;
$$;

create or replace function public.search_kpi_members(
  p_search text default null,
  p_department_id uuid default null,
  p_position_id uuid default null,
  p_limit integer default 50,
  p_offset integer default 0
)
returns table(
  total_count bigint,
  profile_id uuid,
  full_name text,
  student_id text,
  department_name text,
  position_name text
)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
begin
  if not public.can_access_performance('performance.view') then
    raise exception 'Not authorized to view performance members' using errcode = '42501';
  end if;
  return query
  with members as (
    select profile.id, profile.full_name, profile.student_id,
      department.name as department_name,
      position.name as position_name
    from public.volunteer_profiles profile
    left join lateral (
      select membership.department_id
      from public.volunteer_department_memberships membership
      where membership.volunteer_profile_id = profile.id
        and membership.membership_status = 'approved'
      order by membership.is_primary desc, membership.approved_at desc nulls last
      limit 1
    ) primary_department on true
    left join public.club_departments department on department.id = primary_department.department_id
    left join lateral (
      select assignment.club_position_id
      from public.volunteer_club_positions assignment
      where assignment.volunteer_profile_id = profile.id and assignment.status = 'active'
      order by assignment.is_primary desc, assignment.assigned_at desc
      limit 1
    ) primary_position on true
    left join public.club_positions position on position.id = primary_position.club_position_id
    where profile.account_status = 'approved'
      and profile.archived_at is null
      and (p_department_id is null or primary_department.department_id = p_department_id)
      and (p_position_id is null or primary_position.club_position_id = p_position_id)
      and (
        v_search is null
        or profile.full_name ilike '%' || v_search || '%'
        or coalesce(profile.student_id, '') ilike '%' || v_search || '%'
      )
  )
  select count(*) over (), members.id, members.full_name, members.student_id,
    members.department_name, members.position_name
  from members
  order by members.full_name, members.id
  limit greatest(1, least(coalesce(p_limit, 50), 100))
  offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

revoke all on function public.is_active_core_panel_member() from anon, public;
revoke all on function public.can_access_performance(text) from anon, public;
revoke all on function public.create_kpi_evaluation_period(text, date, date) from anon, public;
revoke all on function public.upsert_kpi_contribution_review(uuid, uuid, integer, integer, integer, integer, text) from anon, public;
revoke all on function public.calculate_member_kpi(uuid, uuid) from anon, public;
revoke all on function public.add_kpi_review_note(uuid, text) from anon, public;
revoke all on function public.search_kpi_members(text, uuid, uuid, integer, integer) from anon, public;

grant execute on function public.is_active_core_panel_member() to authenticated;
grant execute on function public.can_access_performance(text) to authenticated;
grant execute on function public.create_kpi_evaluation_period(text, date, date) to authenticated;
grant execute on function public.upsert_kpi_contribution_review(uuid, uuid, integer, integer, integer, integer, text) to authenticated;
grant execute on function public.calculate_member_kpi(uuid, uuid) to authenticated;
grant execute on function public.add_kpi_review_note(uuid, text) to authenticated;
grant execute on function public.search_kpi_members(text, uuid, uuid, integer, integer) to authenticated;

select public.write_club_audit_log(
  'performance.phase71_foundation_ready', 'performance', null, null,
  jsonb_build_object(
    'visibility', 'active_core_panel_only',
    'weights', jsonb_build_object('attendance', 40, 'task', 40, 'contribution', 20),
    'source_models_changed', false
  )
);
