-- Phase 7.2 member performance profile read model.

create or replace function public.get_member_kpi_review(
  p_profile_id uuid,
  p_period_id uuid default null
)
returns jsonb
language plpgsql stable security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_profile public.volunteer_profiles%rowtype;
  v_period public.kpi_evaluation_periods%rowtype;
  v_evaluation public.member_kpi_evaluations%rowtype;
  v_position_name text;
  v_position_start date;
  v_department_name text;
  v_contribution_reviews jsonb;
  v_notes jsonb;
  v_timeline jsonb;
  v_trends jsonb;
  v_reviews jsonb;
  v_plans jsonb;
begin
  if not public.can_access_performance('performance.view') then
    raise exception 'Not authorized to view member performance' using errcode = '42501';
  end if;

  select * into v_profile from public.volunteer_profiles
  where id = p_profile_id and archived_at is null;
  if not found then return null; end if;

  if p_period_id is null then
    select period.* into v_period
    from public.member_kpi_evaluations evaluation
    join public.kpi_evaluation_periods period on period.id = evaluation.period_id
    where evaluation.profile_id = p_profile_id
    order by period.start_date desc, evaluation.calculated_at desc limit 1;
  else
    select * into v_period from public.kpi_evaluation_periods where id = p_period_id;
  end if;
  if v_period.id is null then return null; end if;

  select * into v_evaluation from public.member_kpi_evaluations
  where profile_id = p_profile_id and period_id = v_period.id;
  if not found then return null; end if;

  select position.name, assignment.term_start into v_position_name, v_position_start
  from public.volunteer_club_positions assignment
  join public.club_positions position on position.id = assignment.club_position_id
  where assignment.volunteer_profile_id = p_profile_id
    and assignment.term_start <= v_period.end_date
    and coalesce(assignment.term_end, v_period.end_date) >= v_period.start_date
    and assignment.status in ('active', 'ended', 'completed')
  order by assignment.is_primary desc, assignment.term_start desc limit 1;

  select department.name into v_department_name
  from public.volunteer_department_memberships membership
  join public.club_departments department on department.id = membership.department_id
  where membership.volunteer_profile_id = p_profile_id
    and membership.membership_status = 'approved'
  order by membership.is_primary desc, membership.approved_at desc nulls last limit 1;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', review.id, 'reviewerId', review.reviewer_id,
    'reviewerName', reviewer.full_name, 'leadershipScore', review.leadership_score,
    'teamworkScore', review.teamwork_score, 'initiativeScore', review.initiative_score,
    'problemSolvingScore', review.problem_solving_score, 'reason', review.reason,
    'updatedAt', review.updated_at
  ) order by review.updated_at desc), '[]'::jsonb)
  into v_contribution_reviews
  from public.kpi_contribution_reviews review
  join public.volunteer_profiles reviewer on reviewer.id = review.reviewer_id
  where review.profile_id = p_profile_id and review.period_id = v_period.id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', note.id, 'reviewerName', reviewer.full_name,
    'comment', note.comment, 'createdAt', note.created_at
  ) order by note.created_at desc), '[]'::jsonb)
  into v_notes
  from public.kpi_review_notes note
  join public.volunteer_profiles reviewer on reviewer.id = note.reviewer_id
  where note.evaluation_id = v_evaluation.id;

  with activity_events as (
    select metric.event_id from public.task_performance_metrics metric
    join public.events event on event.id = metric.event_id
    where metric.volunteer_profile_id = p_profile_id
      and event.event_date between v_period.start_date and v_period.end_date
    union
    select duty.event_id from public.event_volunteer_assignments duty
    join public.events event on event.id = duty.event_id
    where duty.volunteer_profile_id = p_profile_id and duty.status <> 'cancelled'
      and event.event_date between v_period.start_date and v_period.end_date
  ), event_rows as (
    select event.id, event.title, event.event_date,
      coalesce(task_metrics.assigned_tasks, 0) as assigned_tasks,
      coalesce(task_metrics.completed_tasks, 0) as completed_tasks,
      coalesce(task_metrics.approved_tasks, 0) as approved_tasks,
      coalesce(task_metrics.delayed_tasks, 0) as delayed_tasks,
      coalesce(task_metrics.revision_count, 0) as revision_count,
      duty.duty_title, duty.status as duty_status
    from activity_events activity
    join public.events event on event.id = activity.event_id
    left join lateral (
      select count(*) as assigned_tasks,
        count(*) filter (where metric.completed_at is not null) as completed_tasks,
        count(*) filter (where metric.approval_status = 'approved') as approved_tasks,
        count(*) filter (where metric.was_late) as delayed_tasks,
        coalesce(sum(metric.revision_count), 0) as revision_count
      from public.task_performance_metrics metric
      where metric.event_id = event.id and metric.volunteer_profile_id = p_profile_id
    ) task_metrics on true
    left join lateral (
      select assignment.duty_title, assignment.status
      from public.event_volunteer_assignments assignment
      where assignment.event_id = event.id
        and assignment.volunteer_profile_id = p_profile_id
        and assignment.status <> 'cancelled'
      order by assignment.created_at desc limit 1
    ) duty on true
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'eventId', id, 'eventTitle', title, 'eventDate', event_date,
    'role', coalesce(duty_title, v_position_name, 'Member'),
    'assignedTasks', assigned_tasks, 'completedTasks', completed_tasks,
    'approvedTasks', approved_tasks, 'delayedTasks', delayed_tasks,
    'revisionCount', revision_count,
    'contributionStatus', case when duty_status = 'completed' or approved_tasks > 0 then 'Approved' else 'Recorded' end
  ) order by event_date desc, title), '[]'::jsonb)
  into v_timeline from event_rows;

  select coalesce(jsonb_agg(jsonb_build_object(
    'periodId', period.id, 'periodName', period.name,
    'finalScore', evaluation.final_score, 'grade', evaluation.grade,
    'calculatedAt', evaluation.calculated_at
  ) order by period.start_date), '[]'::jsonb)
  into v_trends
  from public.member_kpi_evaluations evaluation
  join public.kpi_evaluation_periods period on period.id = evaluation.period_id
  where evaluation.profile_id = p_profile_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', review.id, 'periodId', review.period_id, 'periodName', period.name,
    'reviewerId', review.reviewer_id, 'reviewerName', reviewer.full_name,
    'recommendation', review.recommendation, 'reason', review.reason,
    'createdAt', review.created_at, 'updatedAt', review.updated_at
  ) order by review.created_at desc), '[]'::jsonb)
  into v_reviews
  from public.performance_reviews review
  join public.kpi_evaluation_periods period on period.id = review.period_id
  join public.volunteer_profiles reviewer on reviewer.id = review.reviewer_id
  where review.member_profile_id = p_profile_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', plan.id, 'reviewId', plan.review_id, 'issue', plan.issue,
    'actionPlan', plan.action_plan, 'assignedReviewerId', plan.assigned_reviewer_id,
    'assignedReviewerName', reviewer.full_name, 'reviewDate', plan.review_date,
    'status', plan.status, 'createdAt', plan.created_at, 'updatedAt', plan.updated_at
  ) order by (plan.status = 'active') desc, plan.review_date desc), '[]'::jsonb)
  into v_plans
  from public.improvement_plans plan
  join public.volunteer_profiles reviewer on reviewer.id = plan.assigned_reviewer_id
  where plan.member_profile_id = p_profile_id;

  return jsonb_build_object(
    'member', jsonb_build_object(
      'profileId', v_profile.id, 'fullName', v_profile.full_name,
      'studentId', v_profile.student_id, 'positionName', coalesce(v_position_name, 'No active position'),
      'positionStart', v_position_start, 'departmentName', coalesce(v_department_name, 'No primary department'),
      'joinDate', v_profile.joined_at
    ),
    'period', jsonb_build_object('id', v_period.id, 'name', v_period.name, 'startDate', v_period.start_date, 'endDate', v_period.end_date, 'status', v_period.status),
    'evaluation', to_jsonb(v_evaluation), 'contributionReviews', v_contribution_reviews,
    'reviewNotes', v_notes, 'timeline', v_timeline, 'trends', v_trends,
    'performanceReviews', v_reviews, 'improvementPlans', v_plans
  );
end;
$$;

revoke all on function public.get_member_kpi_review(uuid, uuid) from anon, public;
grant execute on function public.get_member_kpi_review(uuid, uuid) to authenticated;
