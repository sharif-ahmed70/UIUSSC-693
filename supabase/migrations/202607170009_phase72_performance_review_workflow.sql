-- Phase 7.2 secure review, improvement-plan, and report audit workflow.

create or replace function public.create_performance_review(
  p_member_profile_id uuid,
  p_period_id uuid,
  p_recommendation text,
  p_reason text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_review_id uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to create performance reviews' using errcode = '42501';
  end if;
  if p_member_profile_id = v_actor then
    raise exception 'Self-review is not allowed' using errcode = '42501';
  end if;
  if p_recommendation not in ('continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended') then
    raise exception 'Invalid performance recommendation' using errcode = '22023';
  end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'Performance review reason is required' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.member_kpi_evaluations
    where profile_id = p_member_profile_id and period_id = p_period_id
  ) then
    raise exception 'A calculated KPI evaluation is required' using errcode = '22023';
  end if;

  insert into public.performance_reviews (
    member_profile_id, period_id, reviewer_id, recommendation, reason
  ) values (
    p_member_profile_id, p_period_id, v_actor, p_recommendation, btrim(p_reason)
  ) returning id into v_review_id;

  perform public.write_club_audit_log(
    'PERFORMANCE_REVIEW_CREATED', 'performance_review', v_review_id, null,
    jsonb_build_object('target_profile_id', p_member_profile_id, 'period_id', p_period_id, 'recommendation', p_recommendation)
  );
  return v_review_id;
end;
$$;

create or replace function public.update_performance_review(
  p_review_id uuid,
  p_recommendation text,
  p_reason text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_review public.performance_reviews%rowtype;
  v_previous jsonb;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to update performance reviews' using errcode = '42501';
  end if;
  if p_recommendation not in ('continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended') then
    raise exception 'Invalid performance recommendation' using errcode = '22023';
  end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'Performance review reason is required' using errcode = '22023';
  end if;

  select * into v_review from public.performance_reviews where id = p_review_id for update;
  if not found then raise exception 'Performance review not found' using errcode = 'P0002'; end if;
  if v_review.member_profile_id = v_actor then
    raise exception 'Self-review is not allowed' using errcode = '42501';
  end if;
  v_previous := jsonb_build_object('recommendation', v_review.recommendation, 'reason', v_review.reason);

  update public.performance_reviews
  set recommendation = p_recommendation, reason = btrim(p_reason)
  where id = p_review_id returning * into v_review;

  perform public.write_club_audit_log(
    'PERFORMANCE_RECOMMENDATION_UPDATED', 'performance_review', v_review.id, null,
    jsonb_build_object(
      'target_profile_id', v_review.member_profile_id, 'period_id', v_review.period_id,
      'previous', v_previous,
      'current', jsonb_build_object('recommendation', v_review.recommendation, 'reason', v_review.reason)
    )
  );
  return v_review.id;
end;
$$;

create or replace function public.create_improvement_plan(
  p_member_profile_id uuid,
  p_review_id uuid,
  p_issue text,
  p_action_plan text,
  p_assigned_reviewer_id uuid,
  p_review_date date
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_plan_id uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to create improvement plans' using errcode = '42501';
  end if;
  if length(btrim(coalesce(p_issue, ''))) < 3 or length(btrim(coalesce(p_action_plan, ''))) < 3 then
    raise exception 'Issue and expected improvement are required' using errcode = '22023';
  end if;
  if p_review_date is null or p_review_date < current_date then
    raise exception 'Review date must not be in the past' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.performance_reviews
    where id = p_review_id and member_profile_id = p_member_profile_id
  ) then
    raise exception 'Matching performance review not found' using errcode = 'P0002';
  end if;
  if not exists (
    select 1 from public.volunteer_profiles profile
    join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
    join public.club_positions position on position.id = assignment.club_position_id
    where profile.id = p_assigned_reviewer_id
      and profile.account_status = 'approved' and profile.archived_at is null
      and assignment.status = 'active' and assignment.term_start <= current_date
      and (assignment.term_end is null or assignment.term_end >= current_date)
      and position.is_core_panel = true and position.status = 'active' and position.archived_at is null
  ) then
    raise exception 'Assigned reviewer must be an active Core Panel member' using errcode = '22023';
  end if;

  insert into public.improvement_plans (
    member_profile_id, review_id, issue, action_plan,
    assigned_reviewer_id, review_date, status, created_by
  ) values (
    p_member_profile_id, p_review_id, btrim(p_issue), btrim(p_action_plan),
    p_assigned_reviewer_id, p_review_date, 'active', v_actor
  ) returning id into v_plan_id;

  perform public.write_club_audit_log(
    'IMPROVEMENT_PLAN_CREATED', 'improvement_plan', v_plan_id, null,
    jsonb_build_object(
      'target_profile_id', p_member_profile_id, 'review_id', p_review_id,
      'assigned_reviewer_id', p_assigned_reviewer_id, 'review_date', p_review_date
    )
  );
  return v_plan_id;
end;
$$;

create or replace function public.update_improvement_plan_status(
  p_plan_id uuid,
  p_status text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_plan public.improvement_plans%rowtype;
  v_previous text;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to update improvement plans' using errcode = '42501';
  end if;
  if p_status not in ('active', 'completed', 'closed') then
    raise exception 'Invalid improvement plan status' using errcode = '22023';
  end if;

  select * into v_plan from public.improvement_plans where id = p_plan_id for update;
  if not found then raise exception 'Improvement plan not found' using errcode = 'P0002'; end if;
  v_previous := v_plan.status;

  update public.improvement_plans set
    status = p_status,
    closed_at = case when p_status in ('completed', 'closed') then now() else null end,
    closed_by = case when p_status in ('completed', 'closed') then v_actor else null end
  where id = p_plan_id returning * into v_plan;

  perform public.write_club_audit_log(
    'IMPROVEMENT_PLAN_STATUS_UPDATED', 'improvement_plan', v_plan.id, null,
    jsonb_build_object('target_profile_id', v_plan.member_profile_id, 'previous_status', v_previous, 'new_status', v_plan.status)
  );
  return v_plan.id;
end;
$$;

create or replace function public.record_performance_report_generation(
  p_member_profile_id uuid,
  p_period_id uuid,
  p_format text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_evaluation_id uuid;
  v_audit_id uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.view') then
    raise exception 'Not authorized to generate performance reports' using errcode = '42501';
  end if;
  if p_format not in ('pdf', 'excel') then
    raise exception 'Unsupported report format' using errcode = '22023';
  end if;
  select id into v_evaluation_id from public.member_kpi_evaluations
  where profile_id = p_member_profile_id and period_id = p_period_id;
  if v_evaluation_id is null then raise exception 'KPI evaluation not found' using errcode = 'P0002'; end if;

  select public.write_club_audit_log(
    'PERFORMANCE_REPORT_GENERATED', 'member_kpi_evaluation', v_evaluation_id, null,
    jsonb_build_object('target_profile_id', p_member_profile_id, 'period_id', p_period_id, 'format', p_format)
  ) into v_audit_id;
  return v_audit_id;
end;
$$;

revoke all on function public.create_performance_review(uuid, uuid, text, text) from anon, public;
revoke all on function public.update_performance_review(uuid, text, text) from anon, public;
revoke all on function public.create_improvement_plan(uuid, uuid, text, text, uuid, date) from anon, public;
revoke all on function public.update_improvement_plan_status(uuid, text) from anon, public;
revoke all on function public.record_performance_report_generation(uuid, uuid, text) from anon, public;

grant execute on function public.create_performance_review(uuid, uuid, text, text) to authenticated;
grant execute on function public.update_performance_review(uuid, text, text) to authenticated;
grant execute on function public.create_improvement_plan(uuid, uuid, text, text, uuid, date) to authenticated;
grant execute on function public.update_improvement_plan_status(uuid, text) to authenticated;
grant execute on function public.record_performance_report_generation(uuid, uuid, text) to authenticated;

select public.write_club_audit_log(
  'performance.phase72_dashboard_ready', 'performance', null, null,
  jsonb_build_object(
    'calculation_engine_changed', false,
    'visibility', 'effective_core_panel_permissions_only',
    'features', jsonb_build_array('dashboard', 'department_analytics', 'member_review', 'improvement_plans', 'reports')
  )
);
