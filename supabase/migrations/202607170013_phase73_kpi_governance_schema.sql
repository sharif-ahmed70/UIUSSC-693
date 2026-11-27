-- Phase 7.3: KPI governance schema and additive lifecycle extensions.

alter table public.kpi_evaluation_periods
  add column if not exists finalized_by uuid references public.volunteer_profiles(id) on delete restrict,
  add column if not exists finalized_at timestamptz,
  add column if not exists finalization_reason text;

alter table public.kpi_evaluation_periods
  drop constraint if exists kpi_evaluation_periods_status_check;
alter table public.kpi_evaluation_periods
  add constraint kpi_evaluation_periods_status_check
  check (status in ('draft', 'active', 'under_review', 'finalized', 'closed', 'archived'));

alter table public.kpi_evaluation_periods
  add constraint kpi_evaluation_periods_finalization_check
  check (
    (status = 'finalized' and finalized_by is not null and finalized_at is not null and length(btrim(coalesce(finalization_reason, ''))) >= 3)
    or status <> 'finalized'
  ) not valid;

alter table public.improvement_plans
  add column if not exists start_date date,
  add column if not exists end_date date,
  add column if not exists target_score numeric(5,2),
  add column if not exists success_criteria text;

update public.improvement_plans set
  start_date = coalesce(start_date, created_at::date),
  end_date = coalesce(end_date, review_date),
  target_score = coalesce(target_score, 70),
  success_criteria = coalesce(nullif(btrim(success_criteria), ''), action_plan)
where start_date is null or end_date is null or target_score is null or success_criteria is null;

alter table public.improvement_plans
  alter column start_date set not null,
  alter column end_date set not null,
  alter column target_score set not null,
  alter column success_criteria set not null,
  drop constraint if exists improvement_plans_status_check;
alter table public.improvement_plans
  add constraint improvement_plans_status_check check (status in ('active', 'completed', 'failed', 'closed')),
  add constraint improvement_plans_dates_check check (end_date >= start_date and review_date >= start_date),
  add constraint improvement_plans_target_check check (target_score between 0 and 100),
  add constraint improvement_plans_success_criteria_check check (length(btrim(success_criteria)) between 3 and 2000);

create table if not exists public.performance_review_meetings (
  id uuid primary key default gen_random_uuid(),
  evaluation_period_id uuid not null references public.kpi_evaluation_periods(id) on delete restrict,
  member_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  meeting_date date not null,
  attendees uuid[] not null,
  discussion_summary text not null,
  decision text not null,
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint performance_review_meetings_attendees_check check (cardinality(attendees) > 0),
  constraint performance_review_meetings_summary_check check (length(btrim(discussion_summary)) between 3 and 4000),
  constraint performance_review_meetings_decision_check check (
    decision in ('continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended')
  ),
  unique (evaluation_period_id, member_profile_id, meeting_date)
);

alter table public.performance_reviews
  add column if not exists review_meeting_id uuid references public.performance_review_meetings(id) on delete restrict,
  add column if not exists supporting_kpi_data jsonb;

create table if not exists public.performance_recognitions (
  id uuid primary key default gen_random_uuid(),
  member_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  evaluation_period_id uuid references public.kpi_evaluation_periods(id) on delete restrict,
  recognition_type text not null,
  title text not null,
  description text not null,
  given_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint performance_recognitions_type_check check (recognition_type ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint performance_recognitions_title_check check (length(btrim(title)) between 3 and 160),
  constraint performance_recognitions_description_check check (length(btrim(description)) between 3 and 2000)
);

create table if not exists public.kpi_correction_requests (
  id uuid primary key default gen_random_uuid(),
  evaluation_id uuid not null references public.member_kpi_evaluations(id) on delete restrict,
  requested_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  reason text not null,
  requested_changes jsonb not null default '{}'::jsonb,
  status text not null default 'pending',
  reviewed_by uuid references public.volunteer_profiles(id) on delete restrict,
  reviewed_at timestamptz,
  review_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint kpi_correction_requests_reason_check check (length(btrim(reason)) between 3 and 2000),
  constraint kpi_correction_requests_status_check check (status in ('pending', 'approved', 'rejected', 'closed')),
  constraint kpi_correction_requests_review_check check (
    (status = 'pending' and reviewed_by is null and reviewed_at is null)
    or (status <> 'pending' and reviewed_by is not null and reviewed_at is not null and length(btrim(coalesce(review_reason, ''))) >= 3)
  )
);

create table if not exists public.kpi_re_evaluation_links (
  id uuid primary key default gen_random_uuid(),
  member_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  previous_evaluation_id uuid not null references public.member_kpi_evaluations(id) on delete restrict,
  current_evaluation_id uuid not null references public.member_kpi_evaluations(id) on delete restrict,
  result text not null,
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  constraint kpi_re_evaluation_links_distinct_check check (previous_evaluation_id <> current_evaluation_id),
  constraint kpi_re_evaluation_links_result_check check (result in ('improved', 'unchanged', 'declined')),
  unique (previous_evaluation_id, current_evaluation_id)
);

create index if not exists performance_review_meetings_member_period_idx
  on public.performance_review_meetings (member_profile_id, evaluation_period_id, meeting_date desc);
create index if not exists performance_recognitions_member_period_idx
  on public.performance_recognitions (member_profile_id, evaluation_period_id, created_at desc);
create index if not exists kpi_correction_requests_evaluation_status_idx
  on public.kpi_correction_requests (evaluation_id, status, created_at desc);
create index if not exists kpi_re_evaluation_links_member_idx
  on public.kpi_re_evaluation_links (member_profile_id, created_at desc);

drop trigger if exists set_performance_review_meetings_updated_at on public.performance_review_meetings;
create trigger set_performance_review_meetings_updated_at before update on public.performance_review_meetings
for each row execute function public.set_updated_at();
drop trigger if exists set_kpi_correction_requests_updated_at on public.kpi_correction_requests;
create trigger set_kpi_correction_requests_updated_at before update on public.kpi_correction_requests
for each row execute function public.set_updated_at();

alter table public.performance_review_meetings enable row level security;
alter table public.performance_recognitions enable row level security;
alter table public.kpi_correction_requests enable row level security;
alter table public.kpi_re_evaluation_links enable row level security;

revoke all on public.performance_review_meetings from anon, authenticated;
revoke all on public.performance_recognitions from anon, authenticated;
revoke all on public.kpi_correction_requests from anon, authenticated;
revoke all on public.kpi_re_evaluation_links from anon, authenticated;
grant select on public.performance_review_meetings to authenticated;
grant select on public.performance_recognitions to authenticated;
grant select on public.kpi_correction_requests to authenticated;
grant select on public.kpi_re_evaluation_links to authenticated;

create policy performance_review_meetings_core_panel_select on public.performance_review_meetings
for select to authenticated using (public.can_access_performance('performance.view'));
create policy performance_recognitions_core_panel_select on public.performance_recognitions
for select to authenticated using (public.can_access_performance('performance.view'));
create policy kpi_correction_requests_core_panel_select on public.kpi_correction_requests
for select to authenticated using (public.can_access_performance('performance.view'));
create policy kpi_re_evaluation_links_core_panel_select on public.kpi_re_evaluation_links
for select to authenticated using (public.can_access_performance('performance.view'));
