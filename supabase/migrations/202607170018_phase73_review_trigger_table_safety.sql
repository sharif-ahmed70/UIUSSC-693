-- Table-specific review guards avoid cross-table record field resolution.

create or replace function public.enforce_kpi_review_note_window()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_period_id uuid; v_status text; v_evaluation_id uuid;
begin
  v_evaluation_id := case when tg_op = 'DELETE' then old.evaluation_id else new.evaluation_id end;
  select evaluation.period_id into v_period_id from public.member_kpi_evaluations evaluation where evaluation.id = v_evaluation_id;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'under_review' then raise exception 'Review notes can only change while the period is under review' using errcode = '55000'; end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace function public.enforce_performance_review_window()
returns trigger language plpgsql set search_path = public, pg_temp as $$
declare v_period_id uuid; v_status text;
begin
  v_period_id := case when tg_op = 'DELETE' then old.period_id else new.period_id end;
  select status into v_status from public.kpi_evaluation_periods where id = v_period_id;
  if v_status <> 'under_review' then raise exception 'Position recommendations can only change while the period is under review' using errcode = '55000'; end if;
  if tg_op <> 'DELETE' and (new.review_meeting_id is null or new.supporting_kpi_data is null) then
    raise exception 'Position recommendations require a review meeting and supporting KPI snapshot' using errcode = '22023';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

drop trigger if exists enforce_kpi_review_notes_write_window_trigger on public.kpi_review_notes;
create trigger enforce_kpi_review_notes_write_window_trigger
before insert or update or delete on public.kpi_review_notes
for each row execute function public.enforce_kpi_review_note_window();

drop trigger if exists enforce_performance_reviews_write_window_trigger on public.performance_reviews;
create trigger enforce_performance_reviews_write_window_trigger
before insert or update or delete on public.performance_reviews
for each row execute function public.enforce_performance_review_window();

revoke all on function public.enforce_kpi_review_note_window() from anon, authenticated, public;
revoke all on function public.enforce_performance_review_window() from anon, authenticated, public;
