-- Phase 7.3 audited governance actions.

create or replace function public.prepare_improvement_plan_governance_fields()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.start_date := coalesce(new.start_date, current_date);
  new.end_date := coalesce(new.end_date, new.review_date);
  new.target_score := coalesce(new.target_score, 70);
  new.success_criteria := coalesce(nullif(btrim(new.success_criteria), ''), new.action_plan);
  return new;
end;
$$;

drop trigger if exists prepare_improvement_plan_governance_fields_trigger on public.improvement_plans;
create trigger prepare_improvement_plan_governance_fields_trigger
before insert on public.improvement_plans
for each row execute function public.prepare_improvement_plan_governance_fields();

create or replace function public.create_performance_review_meeting(
  p_period_id uuid,
  p_member_profile_id uuid,
  p_meeting_date date,
  p_attendees uuid[],
  p_discussion_summary text,
  p_decision text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_meeting_id uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to record performance meetings' using errcode = '42501';
  end if;
  if p_meeting_date is null or p_meeting_date > current_date then raise exception 'Meeting date cannot be in the future' using errcode = '22023'; end if;
  if cardinality(p_attendees) < 1 or array_position(p_attendees, v_actor) is null then
    raise exception 'Attendees must include the authenticated reviewer' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(p_attendees) attendee where not exists (
    select 1 from public.volunteer_profiles profile where profile.id = attendee and profile.account_status = 'approved' and profile.archived_at is null
  )) then raise exception 'All attendees must be approved profiles' using errcode = '22023'; end if;
  if length(btrim(coalesce(p_discussion_summary, ''))) < 3 then raise exception 'Discussion summary is required' using errcode = '22023'; end if;
  if p_decision not in ('continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended') then
    raise exception 'Invalid meeting decision' using errcode = '22023';
  end if;
  if not exists (select 1 from public.kpi_evaluation_periods where id = p_period_id and status = 'under_review') then
    raise exception 'Evaluation period must be under review' using errcode = '22023';
  end if;
  if not exists (select 1 from public.member_kpi_evaluations where period_id = p_period_id and profile_id = p_member_profile_id) then
    raise exception 'Calculated member evaluation not found' using errcode = 'P0002';
  end if;

  insert into public.performance_review_meetings (
    evaluation_period_id, member_profile_id, meeting_date, attendees,
    discussion_summary, decision, created_by
  ) values (
    p_period_id, p_member_profile_id, p_meeting_date, p_attendees,
    btrim(p_discussion_summary), p_decision, v_actor
  ) returning id into v_meeting_id;

  perform public.write_club_audit_log('PERFORMANCE_REVIEW_MEETING_CREATED', 'performance_review_meeting', v_meeting_id, null,
    jsonb_build_object('target_profile_id', p_member_profile_id, 'period_id', p_period_id, 'decision', p_decision, 'attendee_count', cardinality(p_attendees)));
  return v_meeting_id;
end;
$$;

create or replace function public.create_governance_performance_review(
  p_member_profile_id uuid,
  p_period_id uuid,
  p_review_meeting_id uuid,
  p_recommendation text,
  p_reason text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_evaluation public.member_kpi_evaluations%rowtype;
  v_meeting public.performance_review_meetings%rowtype;
  v_review_id uuid;
  v_snapshot jsonb;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then
    raise exception 'Not authorized to create performance recommendations' using errcode = '42501';
  end if;
  if p_member_profile_id = v_actor then raise exception 'Self-review is not allowed' using errcode = '42501'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 then raise exception 'Recommendation reason is required' using errcode = '22023'; end if;
  if p_recommendation not in ('continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended') then
    raise exception 'Invalid performance recommendation' using errcode = '22023';
  end if;
  select * into v_meeting from public.performance_review_meetings where id = p_review_meeting_id;
  if not found or v_meeting.member_profile_id <> p_member_profile_id or v_meeting.evaluation_period_id <> p_period_id then
    raise exception 'Matching review meeting not found' using errcode = 'P0002';
  end if;
  if v_meeting.decision <> p_recommendation then raise exception 'Recommendation must match the recorded meeting decision' using errcode = '22023'; end if;
  select * into v_evaluation from public.member_kpi_evaluations
  where profile_id = p_member_profile_id and period_id = p_period_id;
  if not found then raise exception 'Calculated member evaluation not found' using errcode = 'P0002'; end if;

  v_snapshot := jsonb_build_object(
    'evaluation_id', v_evaluation.id, 'final_score', v_evaluation.final_score, 'grade', v_evaluation.grade,
    'attendance_percentage', v_evaluation.attendance_percentage, 'attendance_score', v_evaluation.attendance_score,
    'task_completion_score', v_evaluation.task_completion_score, 'task_score', v_evaluation.task_score,
    'contribution_score', v_evaluation.contribution_score, 'calculated_at', v_evaluation.calculated_at
  );
  insert into public.performance_reviews (
    member_profile_id, period_id, reviewer_id, recommendation, reason,
    review_meeting_id, supporting_kpi_data
  ) values (
    p_member_profile_id, p_period_id, v_actor, p_recommendation, btrim(p_reason),
    p_review_meeting_id, v_snapshot
  ) returning id into v_review_id;

  perform public.write_club_audit_log('POSITION_RECOMMENDATION_CREATED', 'performance_review', v_review_id, null,
    jsonb_build_object('target_profile_id', p_member_profile_id, 'period_id', p_period_id,
      'review_meeting_id', p_review_meeting_id, 'recommendation', p_recommendation, 'supporting_kpi_data', v_snapshot));
  return v_review_id;
end;
$$;

create or replace function public.create_governance_improvement_plan(
  p_member_profile_id uuid,
  p_review_id uuid,
  p_issue text,
  p_action_plan text,
  p_assigned_reviewer_id uuid,
  p_start_date date,
  p_end_date date,
  p_target_score numeric,
  p_success_criteria text,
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
  if length(btrim(coalesce(p_issue, ''))) < 3 or length(btrim(coalesce(p_action_plan, ''))) < 3
    or length(btrim(coalesce(p_success_criteria, ''))) < 3 then
    raise exception 'Issue, action, and success criteria are required' using errcode = '22023';
  end if;
  if p_start_date is null or p_end_date < p_start_date or p_review_date < p_start_date or p_target_score not between 0 and 100 then
    raise exception 'Valid dates and target score are required' using errcode = '22023';
  end if;
  if not exists (select 1 from public.performance_reviews where id = p_review_id and member_profile_id = p_member_profile_id) then
    raise exception 'Matching performance review not found' using errcode = 'P0002';
  end if;
  if not exists (select 1 from public.volunteer_profiles profile
    join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
    join public.club_positions position on position.id = assignment.club_position_id
    where profile.id = p_assigned_reviewer_id and profile.account_status = 'approved' and profile.archived_at is null
      and assignment.status = 'active' and position.is_core_panel = true and position.status = 'active' and position.archived_at is null) then
    raise exception 'Assigned reviewer must be an active Core Panel member' using errcode = '22023';
  end if;

  insert into public.improvement_plans (
    member_profile_id, review_id, issue, action_plan, assigned_reviewer_id,
    review_date, status, created_by, start_date, end_date, target_score, success_criteria
  ) values (
    p_member_profile_id, p_review_id, btrim(p_issue), btrim(p_action_plan), p_assigned_reviewer_id,
    p_review_date, 'active', v_actor, p_start_date, p_end_date, p_target_score, btrim(p_success_criteria)
  ) returning id into v_plan_id;
  perform public.write_club_audit_log('IMPROVEMENT_PLAN_CREATED', 'improvement_plan', v_plan_id, null,
    jsonb_build_object('target_profile_id', p_member_profile_id, 'review_id', p_review_id,
      'target_score', p_target_score, 'start_date', p_start_date, 'end_date', p_end_date, 'review_date', p_review_date));
  return v_plan_id;
end;
$$;

create or replace function public.update_improvement_plan_status(p_plan_id uuid, p_status text)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_plan public.improvement_plans%rowtype;
  v_previous text;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then raise exception 'Not authorized to update improvement plans' using errcode = '42501'; end if;
  if p_status not in ('active', 'completed', 'failed', 'closed') then raise exception 'Invalid improvement plan status' using errcode = '22023'; end if;
  select * into v_plan from public.improvement_plans where id = p_plan_id for update;
  if not found then raise exception 'Improvement plan not found' using errcode = 'P0002'; end if;
  v_previous := v_plan.status;
  update public.improvement_plans set status = p_status,
    closed_at = case when p_status in ('completed', 'failed', 'closed') then now() else null end,
    closed_by = case when p_status in ('completed', 'failed', 'closed') then v_actor else null end
  where id = p_plan_id returning * into v_plan;
  perform public.write_club_audit_log('IMPROVEMENT_PLAN_STATUS_UPDATED', 'improvement_plan', v_plan.id, null,
    jsonb_build_object('target_profile_id', v_plan.member_profile_id, 'previous_status', v_previous, 'new_status', v_plan.status));
  return v_plan.id;
end;
$$;

create or replace function public.award_performance_recognition(
  p_member_profile_id uuid,
  p_period_id uuid,
  p_recognition_type text,
  p_title text,
  p_description text
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_id uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then raise exception 'Not authorized to award recognition' using errcode = '42501'; end if;
  if p_member_profile_id = v_actor then raise exception 'Self-recognition is not allowed' using errcode = '42501'; end if;
  if p_recognition_type !~ '^[a-z][a-z0-9_]{1,59}$' or length(btrim(coalesce(p_title, ''))) < 3 or length(btrim(coalesce(p_description, ''))) < 3 then
    raise exception 'Valid recognition type, title, and description are required' using errcode = '22023';
  end if;
  if p_period_id is not null and not exists (select 1 from public.member_kpi_evaluations where profile_id = p_member_profile_id and period_id = p_period_id) then
    raise exception 'Member evaluation not found for recognition period' using errcode = 'P0002';
  end if;
  insert into public.performance_recognitions (member_profile_id, evaluation_period_id, recognition_type, title, description, given_by)
  values (p_member_profile_id, p_period_id, p_recognition_type, btrim(p_title), btrim(p_description), v_actor) returning id into v_id;
  perform public.write_club_audit_log('PERFORMANCE_RECOGNITION_AWARDED', 'performance_recognition', v_id, null,
    jsonb_build_object('target_profile_id', p_member_profile_id, 'period_id', p_period_id, 'recognition_type', p_recognition_type, 'title', btrim(p_title)));
  return v_id;
end;
$$;

create or replace function public.request_kpi_correction(
  p_evaluation_id uuid,
  p_reason text,
  p_requested_changes jsonb
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_id uuid;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then raise exception 'Not authorized to request KPI correction' using errcode = '42501'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 or coalesce(p_requested_changes, '{}'::jsonb) = '{}'::jsonb then
    raise exception 'Correction reason and requested changes are required' using errcode = '22023';
  end if;
  if not exists (select 1 from public.member_kpi_evaluations evaluation
    join public.kpi_evaluation_periods period on period.id = evaluation.period_id
    where evaluation.id = p_evaluation_id and period.status = 'finalized') then
    raise exception 'Corrections can only be requested for finalized evaluations' using errcode = '22023';
  end if;
  if exists (select 1 from public.kpi_correction_requests where evaluation_id = p_evaluation_id and status = 'pending') then
    raise exception 'A correction request is already pending' using errcode = '23505';
  end if;
  insert into public.kpi_correction_requests (evaluation_id, requested_by, reason, requested_changes)
  values (p_evaluation_id, v_actor, btrim(p_reason), p_requested_changes) returning id into v_id;
  perform public.write_club_audit_log('KPI_CORRECTION_REQUESTED', 'kpi_correction_request', v_id, null,
    jsonb_build_object('evaluation_id', p_evaluation_id, 'reason', btrim(p_reason)));
  return v_id;
end;
$$;

create or replace function public.review_kpi_correction_request(p_request_id uuid, p_status text, p_reason text)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_request public.kpi_correction_requests%rowtype;
begin
  if v_actor is null or not public.can_access_performance('performance.manage') then raise exception 'Not authorized to review KPI corrections' using errcode = '42501'; end if;
  if p_status not in ('approved', 'rejected', 'closed') or length(btrim(coalesce(p_reason, ''))) < 3 then raise exception 'Decision and reason are required' using errcode = '22023'; end if;
  select * into v_request from public.kpi_correction_requests where id = p_request_id for update;
  if not found or v_request.status <> 'pending' then raise exception 'Pending correction request not found' using errcode = 'P0002'; end if;
  if v_request.requested_by = v_actor then raise exception 'Self-approval is not allowed' using errcode = '42501'; end if;
  update public.kpi_correction_requests set status = p_status, reviewed_by = v_actor, reviewed_at = now(), review_reason = btrim(p_reason)
  where id = p_request_id;
  perform public.write_club_audit_log('KPI_CORRECTION_REVIEWED', 'kpi_correction_request', p_request_id, null,
    jsonb_build_object('status', p_status, 'reason', btrim(p_reason), 'evaluation_id', v_request.evaluation_id));
  return p_request_id;
end;
$$;

create or replace function public.link_kpi_re_evaluation(p_previous_evaluation_id uuid, p_current_evaluation_id uuid)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_previous public.member_kpi_evaluations%rowtype; v_current public.member_kpi_evaluations%rowtype; v_id uuid; v_result text;
begin
  if v_actor is null or not public.can_access_performance('performance.review') then raise exception 'Not authorized to link KPI re-evaluations' using errcode = '42501'; end if;
  select * into v_previous from public.member_kpi_evaluations where id = p_previous_evaluation_id;
  select * into v_current from public.member_kpi_evaluations where id = p_current_evaluation_id;
  if v_previous.id is null or v_current.id is null or v_previous.profile_id <> v_current.profile_id or v_previous.period_id = v_current.period_id then
    raise exception 'Evaluations must belong to the same member in different periods' using errcode = '22023';
  end if;
  v_result := case when v_current.final_score > v_previous.final_score then 'improved' when v_current.final_score < v_previous.final_score then 'declined' else 'unchanged' end;
  insert into public.kpi_re_evaluation_links (member_profile_id, previous_evaluation_id, current_evaluation_id, result, created_by)
  values (v_current.profile_id, v_previous.id, v_current.id, v_result, v_actor) returning id into v_id;
  perform public.write_club_audit_log('KPI_RE_EVALUATION_LINKED', 'kpi_re_evaluation_link', v_id, null,
    jsonb_build_object('target_profile_id', v_current.profile_id, 'previous_score', v_previous.final_score, 'current_score', v_current.final_score, 'result', v_result));
  return v_id;
end;
$$;

revoke all on function public.prepare_improvement_plan_governance_fields() from anon, authenticated, public;
revoke all on function public.create_performance_review_meeting(uuid, uuid, date, uuid[], text, text) from anon, public;
revoke all on function public.create_governance_performance_review(uuid, uuid, uuid, text, text) from anon, public;
revoke all on function public.create_governance_improvement_plan(uuid, uuid, text, text, uuid, date, date, numeric, text, date) from anon, public;
revoke all on function public.update_improvement_plan_status(uuid, text) from anon, public;
revoke all on function public.award_performance_recognition(uuid, uuid, text, text, text) from anon, public;
revoke all on function public.request_kpi_correction(uuid, text, jsonb) from anon, public;
revoke all on function public.review_kpi_correction_request(uuid, text, text) from anon, public;
revoke all on function public.link_kpi_re_evaluation(uuid, uuid) from anon, public;
grant execute on function public.create_performance_review_meeting(uuid, uuid, date, uuid[], text, text) to authenticated;
grant execute on function public.create_governance_performance_review(uuid, uuid, uuid, text, text) to authenticated;
grant execute on function public.create_governance_improvement_plan(uuid, uuid, text, text, uuid, date, date, numeric, text, date) to authenticated;
grant execute on function public.update_improvement_plan_status(uuid, text) to authenticated;
grant execute on function public.award_performance_recognition(uuid, uuid, text, text, text) to authenticated;
grant execute on function public.request_kpi_correction(uuid, text, jsonb) to authenticated;
grant execute on function public.review_kpi_correction_request(uuid, text, text) to authenticated;
grant execute on function public.link_kpi_re_evaluation(uuid, uuid) to authenticated;
