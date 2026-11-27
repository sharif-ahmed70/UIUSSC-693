-- Automated Blood Support verification notes.
-- Run in a safe development transaction with real fixture users/profile IDs.
-- Do not run against production data without replacing placeholders with dedicated test records.

begin;

-- 1. Public/anon must not read operational blood tables.
set local role anon;
do $$
begin
  if has_table_privilege('anon', 'public.blood_donor_profiles', 'SELECT') then
    raise exception 'Anon can select blood_donor_profiles';
  end if;
  if has_table_privilege('anon', 'public.blood_matches', 'SELECT') then
    raise exception 'Anon can select blood_matches';
  end if;
  if has_function_privilege('anon', 'public.next_batch_donors(uuid)', 'EXECUTE') then
    raise exception 'Anon can execute next_batch_donors';
  end if;
end $$;
reset role;

-- 2. Required RPCs exist and are authenticated-only where appropriate.
do $$
begin
  if not has_function_privilege('authenticated', 'public.submit_blood_request(text,integer,text,text,text)', 'EXECUTE') then
    raise exception 'authenticated cannot execute submit_blood_request';
  end if;
  if has_function_privilege('anon', 'public.submit_blood_request(text,integer,text,text,text)', 'EXECUTE') then
    raise exception 'anon can execute submit_blood_request';
  end if;
  if has_function_privilege('anon', 'public.get_suggested_donors(uuid,integer)', 'EXECUTE') then
    raise exception 'anon can execute get_suggested_donors';
  end if;
  if has_function_privilege('anon', 'public.get_blood_support_kpi_dashboard()', 'EXECUTE') then
    raise exception 'anon can execute KPI dashboard';
  end if;
  if not has_function_privilege('authenticated', 'public.update_my_blood_request(uuid,text,integer,text,text,text)', 'EXECUTE') then
    raise exception 'authenticated cannot execute update_my_blood_request';
  end if;
  if has_function_privilege('anon', 'public.update_my_blood_request(uuid,text,integer,text,text,text)', 'EXECUTE') then
    raise exception 'anon can execute update_my_blood_request';
  end if;
end $$;

-- 3. The database limit trigger must use the requested 3/hour and 8/day thresholds.
do $$
declare
  v_definition text;
begin
  select pg_get_functiondef('public.enforce_verified_blood_request_limits()'::regprocedure) into v_definition;
  if position('v_hour_count >= 3' in v_definition) = 0 then
    raise exception 'Hourly limit is not 3/hour';
  end if;
  if position('v_day_count >= 8' in v_definition) = 0 then
    raise exception 'Daily limit is not 8/day';
  end if;
end $$;

-- 4. Batch function must enforce 5 -> 2 -> cap 20 and use existing blood_matches.
do $$
declare
  v_definition text;
begin
  select pg_get_functiondef('public.next_batch_donors(uuid)'::regprocedure) into v_definition;
  if position('when v_existing_count = 0 then 5 else 2' in lower(v_definition)) = 0 then
    raise exception 'Batch sizing rule missing';
  end if;
  if position('v_existing_count >= 20' in v_definition) = 0 then
    raise exception 'Batch cap missing';
  end if;
  if position('insert into public.blood_matches' in lower(v_definition)) = 0 then
    raise exception 'Batch function is not using blood_matches';
  end if;
end $$;

-- 5. KPI dashboard must be Core Panel/Super Admin only.
do $$
declare
  v_definition text;
begin
  select pg_get_functiondef('public.get_blood_support_kpi_dashboard()'::regprocedure) into v_definition;
  if position('is_core_panel_or_super_admin' in v_definition) = 0 then
    raise exception 'KPI dashboard does not enforce Core Panel/Super Admin access';
  end if;
  if position('bloodGroupDemand' in v_definition) = 0 or position('monthlyTrends' in v_definition) = 0 then
    raise exception 'KPI dashboard is missing demand or monthly trend fields';
  end if;
end $$;

rollback;


