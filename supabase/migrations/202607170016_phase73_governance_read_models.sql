-- Phase 7.3 confidential action-center, member governance, and advisor summary read models.

create or replace function public.get_performance_governance_dashboard(p_period_id uuid default null)
returns jsonb
language plpgsql stable security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_period_id uuid := p_period_id;
  v_period_status text;
  v_waiting bigint;
  v_active_plans bigint;
  v_failed_plans bigint;
  v_pending_finalization bigint;
  v_recognition_opportunities bigint;
begin
  if not public.can_access_performance('performance.view') then raise exception 'Not authorized to view KPI governance' using errcode = '42501'; end if;
  if v_period_id is null then select id into v_period_id from public.kpi_evaluation_periods where status <> 'archived' order by start_date desc, created_at desc limit 1; end if;
  select status into v_period_status from public.kpi_evaluation_periods where id = v_period_id;

  select count(*) into v_waiting from public.member_kpi_evaluations evaluation
  where evaluation.period_id = v_period_id and not exists (
    select 1 from public.performance_review_meetings meeting
    where meeting.evaluation_period_id = evaluation.period_id and meeting.member_profile_id = evaluation.profile_id
  );
  select count(*) into v_active_plans from public.improvement_plans where status = 'active';
  select count(*) into v_failed_plans from public.improvement_plans where status = 'failed';
  select count(*) into v_pending_finalization from public.kpi_evaluation_periods where status = 'under_review';
  select count(*) into v_recognition_opportunities from public.member_kpi_evaluations evaluation
  where evaluation.period_id = v_period_id and evaluation.final_score >= 80 and not exists (
    select 1 from public.performance_recognitions recognition
    where recognition.member_profile_id = evaluation.profile_id and recognition.evaluation_period_id = evaluation.period_id
  );

  return jsonb_build_object(
    'periodId', v_period_id, 'periodStatus', v_period_status,
    'actionCenter', jsonb_build_object(
      'waitingForReview', coalesce(v_waiting, 0), 'activeImprovementPlans', coalesce(v_active_plans, 0),
      'pendingFinalization', coalesce(v_pending_finalization, 0), 'failedImprovementPlans', coalesce(v_failed_plans, 0),
      'recognitionOpportunities', coalesce(v_recognition_opportunities, 0)
    )
  );
end;
$$;

create or replace function public.get_member_kpi_governance(p_profile_id uuid)
returns jsonb
language plpgsql stable security definer
set search_path = public, auth, pg_temp
as $$
declare v_meetings jsonb; v_recognitions jsonb; v_corrections jsonb; v_re_evaluations jsonb;
begin
  if not public.can_access_performance('performance.view') then raise exception 'Not authorized to view KPI governance' using errcode = '42501'; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', meeting.id, 'periodId', meeting.evaluation_period_id, 'periodName', period.name,
    'meetingDate', meeting.meeting_date, 'attendees', meeting.attendees,
    'discussionSummary', meeting.discussion_summary, 'decision', meeting.decision,
    'createdByName', creator.full_name, 'createdAt', meeting.created_at
  ) order by meeting.meeting_date desc), '[]'::jsonb) into v_meetings
  from public.performance_review_meetings meeting
  join public.kpi_evaluation_periods period on period.id = meeting.evaluation_period_id
  join public.volunteer_profiles creator on creator.id = meeting.created_by
  where meeting.member_profile_id = p_profile_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', recognition.id, 'periodId', recognition.evaluation_period_id, 'periodName', period.name,
    'recognitionType', recognition.recognition_type, 'title', recognition.title,
    'description', recognition.description, 'givenByName', giver.full_name, 'createdAt', recognition.created_at
  ) order by recognition.created_at desc), '[]'::jsonb) into v_recognitions
  from public.performance_recognitions recognition
  left join public.kpi_evaluation_periods period on period.id = recognition.evaluation_period_id
  join public.volunteer_profiles giver on giver.id = recognition.given_by
  where recognition.member_profile_id = p_profile_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', request.id, 'evaluationId', request.evaluation_id, 'periodName', period.name,
    'reason', request.reason, 'requestedChanges', request.requested_changes,
    'status', request.status, 'reviewReason', request.review_reason, 'createdAt', request.created_at
  ) order by request.created_at desc), '[]'::jsonb) into v_corrections
  from public.kpi_correction_requests request
  join public.member_kpi_evaluations evaluation on evaluation.id = request.evaluation_id
  join public.kpi_evaluation_periods period on period.id = evaluation.period_id
  where evaluation.profile_id = p_profile_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', link.id, 'previousPeriod', previous_period.name, 'previousScore', previous_eval.final_score,
    'currentPeriod', current_period.name, 'currentScore', current_eval.final_score,
    'result', link.result, 'createdAt', link.created_at
  ) order by link.created_at desc), '[]'::jsonb) into v_re_evaluations
  from public.kpi_re_evaluation_links link
  join public.member_kpi_evaluations previous_eval on previous_eval.id = link.previous_evaluation_id
  join public.kpi_evaluation_periods previous_period on previous_period.id = previous_eval.period_id
  join public.member_kpi_evaluations current_eval on current_eval.id = link.current_evaluation_id
  join public.kpi_evaluation_periods current_period on current_period.id = current_eval.period_id
  where link.member_profile_id = p_profile_id;

  return jsonb_build_object('meetings', v_meetings, 'recognitions', v_recognitions,
    'correctionRequests', v_corrections, 'reEvaluations', v_re_evaluations);
end;
$$;

create or replace function public.get_advisor_performance_summary(p_year integer)
returns jsonb
language plpgsql stable security definer
set search_path = public, auth, pg_temp
as $$
declare v_summary jsonb; v_departments jsonb;
begin
  if not public.can_access_performance('performance.view') then raise exception 'Not authorized to generate advisor summary' using errcode = '42501'; end if;
  if p_year not between 2000 and 2200 then raise exception 'Valid report year is required' using errcode = '22023'; end if;

  with annual_evaluations as (
    select distinct on (evaluation.profile_id, evaluation.period_id) evaluation.*
    from public.member_kpi_evaluations evaluation
    join public.kpi_evaluation_periods period on period.id = evaluation.period_id
    where extract(year from period.end_date) = p_year and period.status in ('finalized', 'archived', 'closed')
  )
  select jsonb_build_object(
    'year', p_year, 'totalEvaluatedMembers', count(distinct profile_id),
    'evaluationCount', count(*), 'averageKpi', coalesce(round(avg(final_score), 2), 0),
    'averageAttendanceScore', coalesce(round(avg(attendance_score), 2), 0),
    'averageTaskScore', coalesce(round(avg(task_score), 2), 0),
    'activityContributionCount', coalesce(sum(additional_contributions), 0),
    'improvementPlanCount', (select count(*) from public.improvement_plans plan where extract(year from plan.created_at) = p_year),
    'completedImprovementPlans', (select count(*) from public.improvement_plans plan where extract(year from plan.created_at) = p_year and status = 'completed'),
    'recognitionCount', (select count(*) from public.performance_recognitions recognition where extract(year from recognition.created_at) = p_year)
  ) into v_summary from annual_evaluations;

  with rows as (
    select coalesce(department.name, 'Unassigned') as department_name, evaluation.final_score,
      evaluation.attendance_score, evaluation.task_score
    from public.member_kpi_evaluations evaluation
    join public.kpi_evaluation_periods period on period.id = evaluation.period_id
    left join lateral (select membership.department_id from public.volunteer_department_memberships membership
      where membership.volunteer_profile_id = evaluation.profile_id and membership.membership_status = 'approved'
      order by membership.is_primary desc, membership.approved_at desc nulls last limit 1) primary_department on true
    left join public.club_departments department on department.id = primary_department.department_id
    where extract(year from period.end_date) = p_year and period.status in ('finalized', 'archived', 'closed')
  ), grouped as (
    select department_name, count(*) member_evaluations, round(avg(final_score), 2) average_kpi,
      round(avg(attendance_score), 2) attendance_score, round(avg(task_score), 2) task_score
    from rows group by department_name
  )
  select coalesce(jsonb_agg(to_jsonb(grouped) order by average_kpi desc), '[]'::jsonb) into v_departments from grouped;
  return v_summary || jsonb_build_object('departments', v_departments);
end;
$$;

revoke all on function public.get_performance_governance_dashboard(uuid) from anon, public;
revoke all on function public.get_member_kpi_governance(uuid) from anon, public;
revoke all on function public.get_advisor_performance_summary(integer) from anon, public;
grant execute on function public.get_performance_governance_dashboard(uuid) to authenticated;
grant execute on function public.get_member_kpi_governance(uuid) to authenticated;
grant execute on function public.get_advisor_performance_summary(integer) to authenticated;

select public.write_club_audit_log('performance.phase73_governance_ready', 'performance', null, null,
  jsonb_build_object('calculation_engine_changed', false, 'member_visibility_added', false,
    'features', jsonb_build_array('period_lifecycle', 'finalization_freeze', 'review_meetings', 'improvement_governance', 'recognition', 'corrections', 'advisor_summary')));
