-- Operation-safe trigger bodies for INSERT, UPDATE, and DELETE execution paths.

create or replace function public.enforce_kpi_evaluation_write_window()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_period_id uuid; v_status text;
begin
  v_period_id := case when tg_op = 'DELETE' then old.period_id else new.period_id end;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'active' then raise exception 'KPI evaluations can only be calculated during an active period' using errcode = '55000'; end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace function public.enforce_kpi_contribution_write_window()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_period_id uuid; v_status text;
begin
  v_period_id := case when tg_op = 'DELETE' then old.period_id else new.period_id end;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'active' then raise exception 'Contribution reviews can only change during an active period' using errcode = '55000'; end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace function public.enforce_kpi_review_write_window()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_period_id uuid; v_status text; v_evaluation_id uuid;
begin
  if tg_table_name = 'kpi_review_notes' then
    v_evaluation_id := case when tg_op = 'DELETE' then old.evaluation_id else new.evaluation_id end;
    select evaluation.period_id into v_period_id from public.member_kpi_evaluations evaluation where evaluation.id = v_evaluation_id;
  else
    v_period_id := case when tg_op = 'DELETE' then old.period_id else new.period_id end;
  end if;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'under_review' then raise exception 'Performance review records can only change while the period is under review' using errcode = '55000'; end if;
  if tg_table_name = 'performance_reviews' and tg_op <> 'DELETE'
    and (new.review_meeting_id is null or new.supporting_kpi_data is null) then
    raise exception 'Position recommendations require a review meeting and supporting KPI snapshot' using errcode = '22023';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace function public.enforce_review_meeting_write_window()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_period_id uuid; v_status text;
begin
  v_period_id := case when tg_op = 'DELETE' then old.evaluation_period_id else new.evaluation_period_id end;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'under_review' then raise exception 'Review meetings can only change while the period is under review' using errcode = '55000'; end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

revoke all on function public.enforce_kpi_evaluation_write_window() from anon, authenticated, public;
revoke all on function public.enforce_kpi_contribution_write_window() from anon, authenticated, public;
revoke all on function public.enforce_kpi_review_write_window() from anon, authenticated, public;
revoke all on function public.enforce_review_meeting_write_window() from anon, authenticated, public;
