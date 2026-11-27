-- Phase 7.2: Core Panel KPI dashboard, reviews, improvement plans, and reports.
-- The Phase 7.1 KPI calculation engine and operational source models are unchanged.

create table if not exists public.performance_reviews (
  id uuid primary key default gen_random_uuid(),
  member_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  period_id uuid not null references public.kpi_evaluation_periods(id) on delete restrict,
  reviewer_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  recommendation text not null,
  reason text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint performance_reviews_no_self_review check (member_profile_id <> reviewer_id),
  constraint performance_reviews_recommendation_check check (
    recommendation in ('continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended')
  ),
  constraint performance_reviews_reason_check check (length(btrim(reason)) between 3 and 2000)
);

create table if not exists public.improvement_plans (
  id uuid primary key default gen_random_uuid(),
  member_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  review_id uuid not null references public.performance_reviews(id) on delete restrict,
  issue text not null,
  action_plan text not null,
  assigned_reviewer_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  review_date date not null,
  status text not null default 'active',
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  closed_at timestamptz,
  closed_by uuid references public.volunteer_profiles(id) on delete restrict,
  constraint improvement_plans_issue_check check (length(btrim(issue)) between 3 and 1000),
  constraint improvement_plans_action_check check (length(btrim(action_plan)) between 3 and 2000),
  constraint improvement_plans_status_check check (status in ('active', 'completed', 'closed')),
  constraint improvement_plans_close_check check (
    (status = 'active' and closed_at is null and closed_by is null)
    or (status in ('completed', 'closed') and closed_at is not null and closed_by is not null)
  )
);

create index if not exists performance_reviews_member_period_idx
  on public.performance_reviews (member_profile_id, period_id, created_at desc);
create index if not exists improvement_plans_member_status_idx
  on public.improvement_plans (member_profile_id, status, review_date);
create index if not exists improvement_plans_review_idx
  on public.improvement_plans (review_id, created_at desc);

drop trigger if exists set_performance_reviews_updated_at on public.performance_reviews;
create trigger set_performance_reviews_updated_at before update on public.performance_reviews
for each row execute function public.set_updated_at();

drop trigger if exists set_improvement_plans_updated_at on public.improvement_plans;
create trigger set_improvement_plans_updated_at before update on public.improvement_plans
for each row execute function public.set_updated_at();

alter table public.performance_reviews enable row level security;
alter table public.improvement_plans enable row level security;
revoke all on public.performance_reviews from anon, authenticated;
revoke all on public.improvement_plans from anon, authenticated;
grant select on public.performance_reviews to authenticated;
grant select on public.improvement_plans to authenticated;

create policy performance_reviews_core_panel_select
on public.performance_reviews for select to authenticated
using (public.can_access_performance('performance.view'));

create policy improvement_plans_core_panel_select
on public.improvement_plans for select to authenticated
using (public.can_access_performance('performance.view'));

create or replace function public.get_performance_dashboard(
  p_period_id uuid default null,
  p_department_id uuid default null
)
returns jsonb
language plpgsql stable security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_period public.kpi_evaluation_periods%rowtype;
  v_summary jsonb;
  v_departments jsonb;
begin
  if not public.can_access_performance('performance.view') then
    raise exception 'Not authorized to view performance analytics' using errcode = '42501';
  end if;

  if p_period_id is null then
    select * into v_period from public.kpi_evaluation_periods
    where status <> 'archived' order by start_date desc, created_at desc limit 1;
  else
    select * into v_period from public.kpi_evaluation_periods
    where id = p_period_id and status <> 'archived';
  end if;

  if v_period.id is null then
    return jsonb_build_object(
      'periodId', null,
      'summary', jsonb_build_object('totalEvaluated', 0, 'averageScore', 0, 'excellentPerformers', 0, 'reviewRequired', 0),
      'departments', '[]'::jsonb
    );
  end if;

  with evaluation_rows as (
    select evaluation.*,
      primary_department.department_id,
      coalesce(department.name, 'Unassigned') as department_name
    from public.member_kpi_evaluations evaluation
    left join lateral (
      select membership.department_id
      from public.volunteer_department_memberships membership
      where membership.volunteer_profile_id = evaluation.profile_id
        and membership.membership_status = 'approved'
      order by membership.is_primary desc, membership.approved_at desc nulls last, membership.created_at desc
      limit 1
    ) primary_department on true
    left join public.club_departments department on department.id = primary_department.department_id
    where evaluation.period_id = v_period.id
      and (p_department_id is null or primary_department.department_id = p_department_id)
  )
  select jsonb_build_object(
    'totalEvaluated', count(*),
    'averageScore', coalesce(round(avg(final_score), 2), 0),
    'excellentPerformers', count(*) filter (where final_score >= 80),
    'reviewRequired', count(*) filter (where grade in ('Needs Improvement', 'Performance Concern'))
  ) into v_summary from evaluation_rows;

  with evaluation_rows as (
    select evaluation.*,
      primary_department.department_id,
      coalesce(department.name, 'Unassigned') as department_name
    from public.member_kpi_evaluations evaluation
    left join lateral (
      select membership.department_id
      from public.volunteer_department_memberships membership
      where membership.volunteer_profile_id = evaluation.profile_id
        and membership.membership_status = 'approved'
      order by membership.is_primary desc, membership.approved_at desc nulls last, membership.created_at desc
      limit 1
    ) primary_department on true
    left join public.club_departments department on department.id = primary_department.department_id
    where evaluation.period_id = v_period.id
      and (p_department_id is null or primary_department.department_id = p_department_id)
  ), department_rows as (
    select department_id, department_name, count(*) as member_count,
      round(avg(final_score), 2) as average_score,
      round(avg(task_score), 2) as task_score,
      round(avg(attendance_score), 2) as attendance_score,
      count(*) filter (where grade in ('Needs Improvement', 'Performance Concern')) as review_required
    from evaluation_rows group by department_id, department_name
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'departmentId', department_id, 'departmentName', department_name,
    'memberCount', member_count, 'averageScore', average_score,
    'taskScore', task_score, 'attendanceScore', attendance_score,
    'reviewRequired', review_required
  ) order by average_score desc, department_name), '[]'::jsonb)
  into v_departments from department_rows;

  return jsonb_build_object('periodId', v_period.id, 'summary', v_summary, 'departments', v_departments);
end;
$$;
