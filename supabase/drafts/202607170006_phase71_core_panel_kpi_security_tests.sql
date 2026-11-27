-- Phase 7.1 authenticated-role acceptance tests.
-- Development only. All disposable writes are rolled back.

begin;

do $$
begin
  if (select count(*) from public.system_permissions where permission_key in ('performance.view', 'performance.review', 'performance.manage')) <> 3 then
    raise exception 'Performance permissions are incomplete';
  end if;
  if to_regclass('public.kpi_evaluation_periods') is null
    or to_regclass('public.member_kpi_evaluations') is null
    or to_regclass('public.kpi_review_notes') is null
    or to_regclass('public.kpi_contribution_reviews') is null then
    raise exception 'KPI foundation tables are incomplete';
  end if;
end;
$$;

select set_config(
  'test.student_auth_id',
  (select id::text from auth.users where email = 'test.student@uiu.ac.bd' limit 1),
  true
);
select set_config(
  'test.panel_auth_id',
  (select id::text from auth.users where email = 'test.volunteer.head@uiu.ac.bd' limit 1),
  true
);
select set_config(
  'test.target_profile_id',
  (select id::text from public.volunteer_profiles where auth_user_id = current_setting('test.panel_auth_id')::uuid limit 1),
  true
);
select set_config(
  'test.core_auth_id',
  (
    select profile.auth_user_id::text
    from public.volunteer_profiles profile
    join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
    join public.club_positions position on position.id = assignment.club_position_id
    where profile.account_status = 'approved'
      and assignment.status = 'active'
      and position.status = 'active'
      and position.is_core_panel = true
      and profile.auth_user_id is not null
    order by assignment.assigned_at
    limit 1
  ),
  true
);

select set_config('request.jwt.claim.sub', current_setting('test.student_auth_id'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
set local role authenticated;
do $$
begin
  if public.can_access_performance('performance.view') then
    raise exception 'UIU Student unexpectedly has KPI access';
  end if;
  begin
    perform public.search_kpi_members(null, null, null, 10, 0);
    raise exception 'UIU Student unexpectedly searched KPI members';
  exception when insufficient_privilege then
    null;
  end;
end;
$$;
reset role;

select set_config('request.jwt.claim.sub', current_setting('test.panel_auth_id'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
set local role authenticated;
do $$
begin
  if public.can_access_performance('performance.view') then
    raise exception 'Non-Core Panel member unexpectedly has KPI access';
  end if;
  begin
    perform public.create_kpi_evaluation_period('Unauthorized test', current_date, current_date);
    raise exception 'Non-Core Panel member unexpectedly created a KPI period';
  exception when insufficient_privilege then
    null;
  end;
end;
$$;
reset role;

select set_config('request.jwt.claim.sub', current_setting('test.core_auth_id'), true);
select set_config('request.jwt.claim.role', 'authenticated', true);
set local role authenticated;
do $$
declare
  v_period_id uuid;
  v_review_id uuid;
  v_evaluation_id uuid;
begin
  if not public.can_access_performance('performance.view')
    or not public.can_access_performance('performance.review')
    or not public.can_access_performance('performance.manage') then
    raise exception 'Active Core Panel capability resolution failed';
  end if;

  select period_id into v_period_id
  from public.create_kpi_evaluation_period('Phase 7.1 rollback test', current_date - 30, current_date);

  select review_id into v_review_id
  from public.upsert_kpi_contribution_review(
    current_setting('test.target_profile_id')::uuid,
    v_period_id,
    4, 4, 4, 4,
    'Rollback-only contribution audit verification'
  );

  select evaluation_id into v_evaluation_id
  from public.calculate_member_kpi(current_setting('test.target_profile_id')::uuid, v_period_id);

  perform public.add_kpi_review_note(v_evaluation_id, 'Rollback-only internal review note');

  if v_review_id is null or v_evaluation_id is null then
    raise exception 'Core Panel KPI workflow did not return identifiers';
  end if;
end;
$$;
reset role;

do $$
begin
  if not exists (
    select 1 from public.club_audit_logs
    where action = 'KPI_CONTRIBUTION_REVIEW_UPDATED'
      and metadata ->> 'target_profile_id' = current_setting('test.target_profile_id')
  ) then
    raise exception 'Contribution review audit event missing';
  end if;
  if not exists (select 1 from public.club_audit_logs where action = 'KPI_CALCULATED') then
    raise exception 'KPI calculation audit event missing';
  end if;
end;
$$;

rollback;
