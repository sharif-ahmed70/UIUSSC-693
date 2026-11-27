-- Phase 7.2 rollback-only acceptance test. Run against development only.
begin;

create temporary table phase72_test_context as
select
  core_profile.id as core_profile_id,
  core_profile.auth_user_id as core_auth_user_id,
  target_profile.id as target_profile_id,
  target_profile.auth_user_id as target_auth_user_id
from lateral (
  select profile.id, profile.auth_user_id
  from public.volunteer_profiles profile
  join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
  join public.club_positions position on position.id = assignment.club_position_id
  where profile.account_status = 'approved' and profile.onboarding_status = 'approved'
    and profile.archived_at is null and assignment.status = 'active'
    and position.is_core_panel = true and position.status = 'active' and position.archived_at is null
  order by assignment.is_primary desc, assignment.term_start desc
  limit 1
) core_profile
cross join lateral (
  select profile.id, profile.auth_user_id
  from public.volunteer_profiles profile
  where profile.account_status = 'approved' and profile.archived_at is null
    and profile.id <> core_profile.id
  order by profile.created_at
  limit 1
) target_profile;

do $$ begin
  if not exists (select 1 from phase72_test_context) then
    raise exception 'Phase 7.2 test requires one active Core Panel profile and one approved target profile';
  end if;
end $$;

grant select on phase72_test_context to authenticated;
set local role authenticated;

-- Known development Volunteer Head is not Core Panel and must be denied.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '9690c34b-b637-4d55-8d3e-b669a45f4c85', 'role', 'authenticated'
)::text, true);

do $$ begin
  begin
    perform public.get_performance_dashboard(null, null);
    raise exception 'Volunteer Head unexpectedly accessed KPI dashboard';
  exception when sqlstate '42501' then null;
  end;
  begin
    perform public.get_performance_reviewers();
    raise exception 'Volunteer Head unexpectedly accessed KPI reviewers';
  exception when sqlstate '42501' then null;
  end;
end $$;

-- Active Core Panel actor receives access through effective performance policies.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select core_auth_user_id from phase72_test_context), 'role', 'authenticated'
)::text, true);

do $$
declare
  v_actor uuid := (select core_profile_id from phase72_test_context);
  v_target uuid := (select target_profile_id from phase72_test_context);
  v_period uuid;
  v_evaluation uuid;
  v_review uuid;
  v_plan uuid;
begin
  if not public.can_access_performance('performance.view')
    or not public.can_access_performance('performance.review')
    or not public.can_access_performance('performance.manage') then
    raise exception 'Core Panel effective KPI permissions are incomplete';
  end if;

  select period_id into v_period
  from public.create_kpi_evaluation_period('Phase 7.2 rollback test', current_date - 30, current_date);

  select evaluation_id into v_evaluation
  from public.calculate_member_kpi(v_target, v_period);

  v_review := public.create_performance_review(
    v_target, v_period, 'improvement_required', 'Development follow-up required for acceptance testing.'
  );
  v_review := public.update_performance_review(
    v_review, 'continue_position', 'Evidence reviewed and recommendation updated during acceptance testing.'
  );
  v_plan := public.create_improvement_plan(
    v_target, v_review, 'Task completion consistency',
    'Complete assigned tasks within agreed deadlines.', v_actor, current_date + 30
  );
  perform public.update_improvement_plan_status(v_plan, 'completed');
  perform public.add_kpi_review_note(v_evaluation, 'Phase 7.2 acceptance review note.');
  perform public.record_performance_report_generation(v_target, v_period, 'pdf');
  perform public.get_performance_dashboard(v_period, null);
  perform public.get_member_kpi_review(v_target, v_period);

  if not exists (select 1 from public.performance_reviews where id = v_review) then
    raise exception 'Performance review was not created';
  end if;
  if not exists (select 1 from public.improvement_plans where id = v_plan and status = 'completed') then
    raise exception 'Improvement plan lifecycle failed';
  end if;
end $$;

reset role;
do $$ begin
  if (select count(*) from public.club_audit_logs
      where action in ('PERFORMANCE_REVIEW_CREATED', 'PERFORMANCE_RECOMMENDATION_UPDATED',
        'IMPROVEMENT_PLAN_CREATED', 'IMPROVEMENT_PLAN_STATUS_UPDATED',
        'KPI_REVIEW_COMMENT_ADDED', 'PERFORMANCE_REPORT_GENERATED')
        and created_at >= transaction_timestamp()) < 6 then
    raise exception 'Expected Phase 7.2 audit actions were not recorded';
  end if;
end $$;

rollback;
