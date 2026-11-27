-- Phase 7.3 period lifecycle and database-enforced KPI freeze rules.

alter table public.improvement_plans drop constraint if exists improvement_plans_close_check;
alter table public.improvement_plans add constraint improvement_plans_close_check check (
  (status = 'active' and closed_at is null and closed_by is null)
  or (status in ('completed', 'failed', 'closed') and closed_at is not null and closed_by is not null)
);

create or replace function public.enforce_kpi_period_transition()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if old.status = new.status then
    if old.status <> 'draft' and (
      old.name is distinct from new.name
      or old.start_date is distinct from new.start_date
      or old.end_date is distinct from new.end_date
    ) then
      raise exception 'Only draft evaluation periods can be edited' using errcode = '22023';
    end if;
    return new;
  end if;

  if not (
    (old.status = 'draft' and new.status = 'active')
    or (old.status = 'active' and new.status = 'under_review')
    or (old.status = 'under_review' and new.status = 'finalized')
    or (old.status = 'finalized' and new.status = 'archived')
    or (old.status = 'closed' and new.status = 'archived')
  ) then
    raise exception 'Invalid KPI evaluation period transition: % to %', old.status, new.status using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists enforce_kpi_period_transition_trigger on public.kpi_evaluation_periods;
create trigger enforce_kpi_period_transition_trigger
before update on public.kpi_evaluation_periods
for each row execute function public.enforce_kpi_period_transition();

create or replace function public.enforce_kpi_evaluation_write_window()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_period_id uuid := coalesce(new.period_id, old.period_id);
  v_status text;
begin
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'active' then
    raise exception 'KPI evaluations can only be calculated during an active period' using errcode = '55000';
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists enforce_kpi_evaluation_write_window_trigger on public.member_kpi_evaluations;
create trigger enforce_kpi_evaluation_write_window_trigger
before insert or update or delete on public.member_kpi_evaluations
for each row execute function public.enforce_kpi_evaluation_write_window();

create or replace function public.enforce_kpi_contribution_write_window()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_period_id uuid := coalesce(new.period_id, old.period_id);
  v_status text;
begin
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'active' then
    raise exception 'Contribution reviews can only change during an active period' using errcode = '55000';
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists enforce_kpi_contribution_write_window_trigger on public.kpi_contribution_reviews;
create trigger enforce_kpi_contribution_write_window_trigger
before insert or update or delete on public.kpi_contribution_reviews
for each row execute function public.enforce_kpi_contribution_write_window();

create or replace function public.enforce_kpi_review_write_window()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_period_id uuid;
  v_status text;
begin
  if tg_table_name = 'kpi_review_notes' then
    select evaluation.period_id into v_period_id
    from public.member_kpi_evaluations evaluation
    where evaluation.id = coalesce(new.evaluation_id, old.evaluation_id);
  else
    v_period_id := coalesce(new.period_id, old.period_id);
  end if;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'under_review' then
    raise exception 'Performance review records can only change while the period is under review' using errcode = '55000';
  end if;
  if tg_table_name = 'performance_reviews' and tg_op in ('INSERT', 'UPDATE') then
    if new.review_meeting_id is null or new.supporting_kpi_data is null then
      raise exception 'Position recommendations require a review meeting and supporting KPI snapshot' using errcode = '22023';
    end if;
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists enforce_kpi_review_notes_write_window_trigger on public.kpi_review_notes;
create trigger enforce_kpi_review_notes_write_window_trigger
before insert or update or delete on public.kpi_review_notes
for each row execute function public.enforce_kpi_review_write_window();
drop trigger if exists enforce_performance_reviews_write_window_trigger on public.performance_reviews;
create trigger enforce_performance_reviews_write_window_trigger
before insert or update or delete on public.performance_reviews
for each row execute function public.enforce_kpi_review_write_window();

create or replace function public.enforce_review_meeting_write_window()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_period_id uuid := coalesce(new.evaluation_period_id, old.evaluation_period_id);
  v_status text;
begin
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'under_review' then
    raise exception 'Review meetings can only change while the period is under review' using errcode = '55000';
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists enforce_review_meeting_write_window_trigger on public.performance_review_meetings;
create trigger enforce_review_meeting_write_window_trigger
before insert or update or delete on public.performance_review_meetings
for each row execute function public.enforce_review_meeting_write_window();

create or replace function public.update_kpi_evaluation_period(
  p_period_id uuid,
  p_name text,
  p_start_date date,
  p_end_date date
)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
begin
  if v_actor is null or not public.can_access_performance('performance.manage') then
    raise exception 'Not authorized to edit KPI periods' using errcode = '42501';
  end if;
  if length(btrim(coalesce(p_name, ''))) < 3 or p_start_date is null or p_end_date < p_start_date then
    raise exception 'Valid period name and dates are required' using errcode = '22023';
  end if;
  update public.kpi_evaluation_periods
  set name = btrim(p_name), start_date = p_start_date, end_date = p_end_date
  where id = p_period_id and status = 'draft';
  if not found then raise exception 'Draft evaluation period not found' using errcode = 'P0002'; end if;
  perform public.write_club_audit_log('KPI_PERIOD_UPDATED', 'kpi_evaluation_period', p_period_id, null,
    jsonb_build_object('name', btrim(p_name), 'start_date', p_start_date, 'end_date', p_end_date));
  return p_period_id;
end;
$$;

create or replace function public.transition_kpi_evaluation_period(
  p_period_id uuid,
  p_target_status text,
  p_reason text
)
returns text
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_period public.kpi_evaluation_periods%rowtype;
begin
  if v_actor is null or not public.can_access_performance('performance.manage') then
    raise exception 'Not authorized to manage KPI periods' using errcode = '42501';
  end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 then raise exception 'Transition reason is required' using errcode = '22023'; end if;
  if p_target_status not in ('active', 'under_review', 'archived') then
    raise exception 'Unsupported period transition' using errcode = '22023';
  end if;
  select * into v_period from public.kpi_evaluation_periods where id = p_period_id for update;
  if not found then raise exception 'Evaluation period not found' using errcode = 'P0002'; end if;
  update public.kpi_evaluation_periods set status = p_target_status where id = p_period_id;
  perform public.write_club_audit_log('KPI_PERIOD_STATUS_CHANGED', 'kpi_evaluation_period', p_period_id, null,
    jsonb_build_object('previous_status', v_period.status, 'new_status', p_target_status, 'reason', btrim(p_reason)));
  return p_target_status;
end;
$$;

create or replace function public.finalize_kpi_evaluation_period(
  p_period_id uuid,
  p_reason text
)
returns text
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_period public.kpi_evaluation_periods%rowtype;
begin
  if v_actor is null or not public.can_access_performance('performance.manage') then
    raise exception 'Not authorized to finalize KPI periods' using errcode = '42501';
  end if;
  if length(btrim(coalesce(p_reason, ''))) < 3 then raise exception 'Finalization reason is required' using errcode = '22023'; end if;
  select * into v_period from public.kpi_evaluation_periods where id = p_period_id for update;
  if not found or v_period.status <> 'under_review' then
    raise exception 'Only an under-review period can be finalized' using errcode = '22023';
  end if;
  if not exists (select 1 from public.member_kpi_evaluations where period_id = p_period_id) then
    raise exception 'At least one calculated evaluation is required' using errcode = '22023';
  end if;
  update public.kpi_evaluation_periods set
    status = 'finalized', finalized_by = v_actor, finalized_at = now(), finalization_reason = btrim(p_reason)
  where id = p_period_id;
  perform public.write_club_audit_log('KPI_EVALUATION_FINALIZED', 'kpi_evaluation_period', p_period_id, null,
    jsonb_build_object('reason', btrim(p_reason), 'evaluation_count', (select count(*) from public.member_kpi_evaluations where period_id = p_period_id)));
  return 'finalized';
end;
$$;

revoke all on function public.enforce_kpi_period_transition() from anon, authenticated, public;
revoke all on function public.enforce_kpi_evaluation_write_window() from anon, authenticated, public;
revoke all on function public.enforce_kpi_contribution_write_window() from anon, authenticated, public;
revoke all on function public.enforce_kpi_review_write_window() from anon, authenticated, public;
revoke all on function public.enforce_review_meeting_write_window() from anon, authenticated, public;
revoke all on function public.update_kpi_evaluation_period(uuid, text, date, date) from anon, public;
revoke all on function public.transition_kpi_evaluation_period(uuid, text, text) from anon, public;
revoke all on function public.finalize_kpi_evaluation_period(uuid, text) from anon, public;
grant execute on function public.update_kpi_evaluation_period(uuid, text, date, date) to authenticated;
grant execute on function public.transition_kpi_evaluation_period(uuid, text, text) to authenticated;
grant execute on function public.finalize_kpi_evaluation_period(uuid, text) to authenticated;
