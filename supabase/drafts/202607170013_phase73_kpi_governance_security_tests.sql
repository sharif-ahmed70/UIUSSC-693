-- Phase 7.3 rollback-only governance acceptance test. Development project only.
begin;

create temporary table phase73_test_context as
select core_profile.id core_profile_id, core_profile.auth_user_id core_auth_user_id,
  target_profile.id target_profile_id
from lateral (
  select profile.id, profile.auth_user_id
  from public.volunteer_profiles profile
  join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
  join public.club_positions position on position.id = assignment.club_position_id
  where profile.account_status = 'approved' and profile.onboarding_status = 'approved'
    and profile.archived_at is null and assignment.status = 'active'
    and position.is_core_panel = true and position.status = 'active' and position.archived_at is null
  order by assignment.is_primary desc, assignment.term_start desc limit 1
) core_profile
cross join lateral (
  select profile.id from public.volunteer_profiles profile
  where profile.account_status = 'approved' and profile.archived_at is null and profile.id <> core_profile.id
  order by profile.created_at limit 1
) target_profile;

do $$ begin
  if not exists (select 1 from phase73_test_context) then
    raise exception 'Test requires one active Core Panel actor and one approved target member';
  end if;
end $$;
grant select on phase73_test_context to authenticated;
set local role authenticated;

-- Development Volunteer Head must remain outside confidential governance.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '9690c34b-b637-4d55-8d3e-b669a45f4c85', 'role', 'authenticated'
)::text, true);
do $$ begin
  begin perform public.get_performance_governance_dashboard(null); raise exception 'Volunteer Head accessed governance';
  exception when sqlstate '42501' then null; end;
  begin perform public.transition_kpi_evaluation_period(gen_random_uuid(), 'active', 'Unauthorized test'); raise exception 'Volunteer Head changed lifecycle';
  exception when sqlstate '42501' then null; end;
end $$;

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select core_auth_user_id from phase73_test_context), 'role', 'authenticated'
)::text, true);

do $$
declare
  v_actor uuid := (select core_profile_id from phase73_test_context);
  v_target uuid := (select target_profile_id from phase73_test_context);
  v_period uuid;
  v_evaluation uuid;
  v_meeting uuid;
  v_review uuid;
  v_plan uuid;
  v_recognition uuid;
  v_correction uuid;
begin
  select period_id into v_period from public.create_kpi_evaluation_period(
    'Phase 7.3 rollback test', current_date - 30, current_date
  );

  begin
    perform public.calculate_member_kpi(v_target, v_period);
    raise exception 'Draft period unexpectedly allowed KPI calculation';
  exception when sqlstate '55000' then null; end;

  perform public.transition_kpi_evaluation_period(v_period, 'active', 'Open calculation window');
  perform public.upsert_kpi_contribution_review(v_target, v_period, 4, 4, 4, 4, 'Governance acceptance contribution evidence.');
  select evaluation_id into v_evaluation from public.calculate_member_kpi(v_target, v_period);
  perform public.transition_kpi_evaluation_period(v_period, 'under_review', 'Calculation window complete');

  begin
    perform public.calculate_member_kpi(v_target, v_period);
    raise exception 'Under-review period unexpectedly allowed recalculation';
  exception when sqlstate '22023' then null; end;

  v_meeting := public.create_performance_review_meeting(
    v_period, v_target, current_date, array[v_actor],
    'Core Panel reviewed attendance, tasks, and contribution evidence.', 'improvement_required'
  );
  v_review := public.create_governance_performance_review(
    v_target, v_period, v_meeting, 'improvement_required',
    'Development opportunity supported by the frozen KPI evidence.'
  );
  perform public.add_kpi_review_note(v_evaluation, 'Official review-cycle note.');
  v_plan := public.create_governance_improvement_plan(
    v_target, v_review, 'Task deadline consistency', 'Complete assigned work before deadline', v_actor,
    current_date, current_date + 30, 70, 'Reach KPI 70 and complete all assigned tasks on time', current_date + 30
  );
  v_recognition := public.award_performance_recognition(
    v_target, v_period, 'leadership_support', 'Leadership Support', 'Supported team coordination during the evaluation cycle.'
  );

  perform public.finalize_kpi_evaluation_period(v_period, 'Core Panel review cycle completed');

  begin
    perform public.update_performance_review(v_review, 'continue_position', 'Attempted post-finalization overwrite');
    raise exception 'Finalized recommendation was overwritten';
  exception when sqlstate '55000' then null; end;
  begin
    perform public.upsert_kpi_contribution_review(v_target, v_period, 5, 5, 5, 5, 'Attempted frozen contribution update');
    raise exception 'Finalized contribution was overwritten';
  exception when sqlstate '22023' then null; end;

  v_correction := public.request_kpi_correction(
    v_evaluation, 'Attendance source record requires verification',
    jsonb_build_object('field', 'attendance_percentage', 'requested_action', 'verify source records')
  );

  if not exists (select 1 from public.performance_review_meetings where id = v_meeting) then raise exception 'Meeting missing'; end if;
  if not exists (select 1 from public.performance_reviews where id = v_review and review_meeting_id = v_meeting and supporting_kpi_data is not null) then raise exception 'Recommendation evidence missing'; end if;
  if not exists (select 1 from public.improvement_plans where id = v_plan and target_score = 70) then raise exception 'Enhanced plan missing'; end if;
  if not exists (select 1 from public.performance_recognitions where id = v_recognition) then raise exception 'Recognition missing'; end if;
  if not exists (select 1 from public.kpi_correction_requests where id = v_correction and status = 'pending') then raise exception 'Correction request missing'; end if;
  if (public.get_performance_governance_dashboard(v_period)->>'periodStatus') <> 'finalized' then raise exception 'Governance dashboard status mismatch'; end if;
  perform public.get_member_kpi_governance(v_target);
  perform public.get_advisor_performance_summary(extract(year from current_date)::integer);
  perform public.record_advisor_performance_report_generation(extract(year from current_date)::integer, 'pdf');
end $$;

reset role;
do $$ begin
  if (select count(*) from public.club_audit_logs where created_at >= transaction_timestamp() and action in (
    'KPI_PERIOD_STATUS_CHANGED', 'PERFORMANCE_REVIEW_MEETING_CREATED', 'POSITION_RECOMMENDATION_CREATED',
    'IMPROVEMENT_PLAN_CREATED', 'PERFORMANCE_RECOGNITION_AWARDED', 'KPI_EVALUATION_FINALIZED', 'KPI_CORRECTION_REQUESTED',
    'ADVISOR_PERFORMANCE_REPORT_GENERATED'
  )) < 9 then raise exception 'Expected governance audit actions were not recorded'; end if;
end $$;

rollback;
