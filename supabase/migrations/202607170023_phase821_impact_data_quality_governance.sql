-- Phase 8.2.1: Impact data quality and governance.
-- Phase 8.1 records, Phase 8.2 analytics, and RPC-only privacy remain authoritative.

alter table public.event_impact_records
  drop constraint if exists event_impact_records_status_check;
alter table public.event_impact_records
  add constraint event_impact_records_status_check
  check (status in ('draft', 'submitted', 'under_review', 'verified', 'published', 'rejected', 'correction_required'));

create table if not exists public.impact_reporting_periods (
  id uuid primary key default gen_random_uuid(),
  reporting_year integer not null unique,
  status text not null default 'draft',
  reviewed_by uuid references public.volunteer_profiles(id) on delete set null,
  reviewed_at timestamptz,
  finalized_by uuid references public.volunteer_profiles(id) on delete set null,
  finalized_at timestamptz,
  reason text,
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint impact_reporting_periods_year_check check (reporting_year between 2000 and 2200),
  constraint impact_reporting_periods_status_check check (status in ('draft', 'reviewed', 'finalized')),
  constraint impact_reporting_periods_reviewed_check check (status = 'draft' or (reviewed_by is not null and reviewed_at is not null)),
  constraint impact_reporting_periods_finalized_check check (status <> 'finalized' or (finalized_by is not null and finalized_at is not null))
);

create table if not exists public.impact_correction_requests (
  id uuid primary key default gen_random_uuid(),
  impact_record_id uuid not null references public.event_impact_records(id) on delete restrict,
  requested_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  reason text not null,
  old_value_snapshot jsonb not null,
  new_value_snapshot jsonb not null,
  status text not null default 'pending',
  reviewed_by uuid references public.volunteer_profiles(id) on delete set null,
  reviewed_at timestamptz,
  review_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint impact_correction_requests_reason_check check (length(btrim(reason)) between 5 and 2000),
  constraint impact_correction_requests_status_check check (status in ('pending', 'approved', 'rejected')),
  constraint impact_correction_requests_review_check check (status = 'pending' or (reviewed_by is not null and reviewed_at is not null)),
  constraint impact_correction_requests_safe_snapshot_check check (
    not (old_value_snapshot ?| array['password', 'token', 'service_role_key', 'email', 'phone', 'student_id'])
    and not (new_value_snapshot ?| array['password', 'token', 'service_role_key', 'email', 'phone', 'student_id'])
  )
);

create unique index if not exists impact_correction_requests_one_pending_idx
on public.impact_correction_requests (impact_record_id) where status = 'pending';
create index if not exists impact_correction_requests_status_idx
on public.impact_correction_requests (status, created_at desc);

drop trigger if exists set_impact_reporting_periods_updated_at on public.impact_reporting_periods;
create trigger set_impact_reporting_periods_updated_at before update on public.impact_reporting_periods
for each row execute function public.set_updated_at();
drop trigger if exists set_impact_correction_requests_updated_at on public.impact_correction_requests;
create trigger set_impact_correction_requests_updated_at before update on public.impact_correction_requests
for each row execute function public.set_updated_at();

alter table public.impact_reporting_periods enable row level security;
alter table public.impact_correction_requests enable row level security;
revoke all on table public.impact_reporting_periods from anon, authenticated, public;
revoke all on table public.impact_correction_requests from anon, authenticated, public;

create or replace function public.is_event_impact_eligible(p_event_id uuid)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select exists (
    select 1 from public.events event
    left join public.club_event_operations operation on operation.event_id = event.id
    where event.id = p_event_id
      and event.status not in ('cancelled', 'archived')
      and (event.status = 'completed' or operation.operational_status = 'completed')
  )
$$;

create or replace function public.is_impact_period_finalized(p_event_id uuid)
returns boolean language sql stable security definer set search_path = public, auth, pg_temp as $$
  select exists (
    select 1 from public.events event
    join public.impact_reporting_periods period on period.reporting_year = extract(year from event.event_date)::integer
    where event.id = p_event_id and period.status = 'finalized'
  )
$$;

create or replace function public.get_impact_completeness(p_impact_record_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, auth, pg_temp as $$
declare v_record public.event_impact_records%rowtype; v_score integer := 0; v_has_category boolean; v_has_sdg boolean; v_has_operational boolean;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if not public.can_access_impact('impact.view', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  v_has_category := exists (select 1 from public.event_impact_categories where event_id = v_record.event_id);
  v_has_sdg := exists (select 1 from public.event_sdg_mappings where event_id = v_record.event_id);
  v_has_operational := exists (
    select 1 from public.volunteer_department_attendance_events ae join public.volunteer_attendance_records ar on ar.attendance_event_id = ae.id
    where ae.event_id = v_record.event_id and ar.attendance_status = 'present'
    union all select 1 from public.event_volunteer_assignments eva where eva.event_id = v_record.event_id and eva.status <> 'cancelled'
    union all select 1 from public.event_department_tasks task where task.event_id = v_record.event_id and task.task_status = 'completed'
  );
  v_score := (case when length(btrim(coalesce(v_record.impact_summary, ''))) >= 10 then 20 else 0 end)
    + (case when v_has_category then 15 else 0 end)
    + (case when v_record.participant_count > 0 then 15 else 0 end)
    + (case when v_record.volunteer_count > 0 then 15 else 0 end)
    + (case when v_record.beneficiary_count > 0 then 15 else 0 end)
    + (case when v_has_sdg then 10 else 0 end)
    + (case when v_has_operational then 10 else 0 end);
  return jsonb_build_object(
    'score', v_score,
    'requiredComplete', length(btrim(coalesce(v_record.impact_summary, ''))) >= 10 and v_has_category
      and v_record.participant_count > 0 and v_record.volunteer_count > 0 and v_record.beneficiary_count > 0,
    'checks', jsonb_build_object(
      'impactSummary', length(btrim(coalesce(v_record.impact_summary, ''))) >= 10,
      'category', v_has_category, 'participantData', v_record.participant_count > 0,
      'volunteerData', v_record.volunteer_count > 0, 'beneficiaryData', v_record.beneficiary_count > 0,
      'sdgMapping', v_has_sdg, 'operationalContribution', v_has_operational
    )
  );
end;
$$;

create or replace function public.assert_impact_normal_change_allowed(p_event_id uuid)
returns void language plpgsql stable security definer set search_path = public, auth, pg_temp as $$
begin
  if public.is_impact_period_finalized(p_event_id) then
    raise exception 'Impact reporting period is finalized; use the audited correction workflow' using errcode = '55000';
  end if;
end;
$$;

create or replace function public.submit_event_impact_record(p_impact_record_id uuid)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype; v_quality jsonb;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.manage', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  perform public.assert_impact_normal_change_allowed(v_record.event_id);
  if v_record.status <> 'draft' then raise exception 'Only draft records can be submitted' using errcode = '55000'; end if;
  if not public.is_event_impact_eligible(v_record.event_id) then raise exception 'Event must be completed before impact submission' using errcode = '22023'; end if;
  v_quality := public.get_impact_completeness(v_record.id);
  if not coalesce((v_quality->>'requiredComplete')::boolean, false) then
    raise exception 'Required impact fields and category must be complete before submission' using errcode = '22023';
  end if;
  update public.event_impact_records set status = 'submitted', submitted_by = v_actor, submitted_at = now(), rejection_reason = null where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_SUBMITTED', 'event_impact_record', p_impact_record_id, null,
    jsonb_build_object('event_id', v_record.event_id, 'completeness_score', v_quality->'score'));
  return 'submitted';
end;
$$;

create or replace function public.start_impact_verification(p_impact_record_id uuid)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  perform public.assert_impact_normal_change_allowed(v_record.event_id);
  if v_record.status <> 'submitted' then raise exception 'Only submitted records can enter review' using errcode = '55000'; end if;
  update public.event_impact_records set status = 'under_review' where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_VERIFICATION_STARTED', 'event_impact_record', p_impact_record_id, null, jsonb_build_object('event_id', v_record.event_id));
  return 'under_review';
end;
$$;

create or replace function public.verify_event_impact_record(p_impact_record_id uuid)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype; v_quality jsonb;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  perform public.assert_impact_normal_change_allowed(v_record.event_id);
  if v_actor = v_record.created_by then raise exception 'Impact records cannot be self-verified' using errcode = '42501'; end if;
  if v_record.status <> 'under_review' then raise exception 'Impact record must be under review before verification' using errcode = '55000'; end if;
  v_quality := public.get_impact_completeness(v_record.id);
  if not coalesce((v_quality->>'requiredComplete')::boolean, false) then raise exception 'Impact record is incomplete' using errcode = '22023'; end if;
  update public.event_impact_records set status = 'verified', verified_by = v_actor, verified_at = now() where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_VERIFIED', 'event_impact_record', p_impact_record_id, null,
    jsonb_build_object('event_id', v_record.event_id, 'completeness_score', v_quality->'score'));
  return 'verified';
end;
$$;

create or replace function public.reject_event_impact_record(p_impact_record_id uuid, p_reason text)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  perform public.assert_impact_normal_change_allowed(v_record.event_id);
  if v_record.status <> 'under_review' then raise exception 'Only records under review can be rejected' using errcode = '55000'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'Rejection reason must contain at least 5 characters' using errcode = '22023'; end if;
  update public.event_impact_records set status = 'rejected', rejection_reason = btrim(p_reason), rejected_by = v_actor, rejected_at = now() where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_REJECTED', 'event_impact_record', p_impact_record_id, null,
    jsonb_build_object('event_id', v_record.event_id, 'reason', btrim(p_reason)));
  return 'rejected';
end;
$$;

create or replace function public.request_impact_record_revision(p_impact_record_id uuid, p_reason text)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  perform public.assert_impact_normal_change_allowed(v_record.event_id);
  if v_record.status <> 'under_review' then raise exception 'Only records under review can require correction' using errcode = '55000'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'Correction reason must contain at least 5 characters' using errcode = '22023'; end if;
  update public.event_impact_records set status = 'correction_required', rejection_reason = btrim(p_reason), rejected_by = v_actor, rejected_at = now() where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_CORRECTION_REQUIRED', 'event_impact_record', p_impact_record_id, null,
    jsonb_build_object('event_id', v_record.event_id, 'reason', btrim(p_reason)));
  return 'correction_required';
end;
$$;

create or replace function public.reopen_impact_record_for_revision(p_impact_record_id uuid)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.manage', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  perform public.assert_impact_normal_change_allowed(v_record.event_id);
  if v_record.status not in ('rejected', 'correction_required') then raise exception 'Record does not require revision' using errcode = '55000'; end if;
  update public.event_impact_records set status = 'draft', submitted_by = null, submitted_at = null where id = p_impact_record_id;
  perform public.write_club_audit_log('IMPACT_REVISION_REOPENED', 'event_impact_record', p_impact_record_id, null, jsonb_build_object('event_id', v_record.event_id));
  return 'draft';
end;
$$;

create or replace function public.guard_event_impact_record_update()
returns trigger language plpgsql security definer set search_path = public, auth, pg_temp as $$
begin
  if old.status in ('verified', 'published') and current_setting('uiussc.impact_lifecycle_action', true) not in ('publish', 'approved_correction') then
    raise exception 'Verified impact records require the controlled correction workflow' using errcode = '55000';
  end if;
  return new;
end;
$$;

create or replace function public.guard_finalized_impact_period_change()
returns trigger language plpgsql security definer set search_path = public, auth, pg_temp as $$
begin
  if public.is_impact_period_finalized(new.event_id)
    and current_setting('uiussc.impact_lifecycle_action', true) <> 'approved_correction' then
    raise exception 'Impact reporting period is finalized; use the audited correction workflow' using errcode = '55000';
  end if;
  return new;
end;
$$;

drop trigger if exists guard_finalized_impact_period_change on public.event_impact_records;
create trigger guard_finalized_impact_period_change
before insert or update on public.event_impact_records
for each row execute function public.guard_finalized_impact_period_change();
create or replace function public.create_impact_correction_request(
  p_impact_record_id uuid, p_reason text, p_proposed_values jsonb
)
returns uuid language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_record public.event_impact_records%rowtype; v_old jsonb; v_new jsonb; v_request uuid;
begin
  select * into v_record from public.event_impact_records where id = p_impact_record_id for update;
  if not found then raise exception 'Impact record not found' using errcode = 'P0002'; end if;
  if v_actor is null or not public.can_access_impact('impact.manage', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_record.status not in ('verified', 'published') then raise exception 'Only verified or published records use correction requests' using errcode = '55000'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'Correction reason must contain at least 5 characters' using errcode = '22023'; end if;
  if exists (select 1 from public.impact_correction_requests where impact_record_id = p_impact_record_id and status = 'pending') then
    raise exception 'A correction request is already pending' using errcode = '23505';
  end if;
  v_old := jsonb_build_object(
    'participant_count', v_record.participant_count, 'volunteer_count', v_record.volunteer_count,
    'volunteer_hours', v_record.volunteer_hours, 'beneficiary_count', v_record.beneficiary_count,
    'direct_beneficiary_count', v_record.direct_beneficiary_count, 'indirect_beneficiary_count', v_record.indirect_beneficiary_count,
    'budget_used', v_record.budget_used, 'donation_amount', v_record.donation_amount,
    'impact_summary', v_record.impact_summary, 'success_notes', v_record.success_notes, 'challenges', v_record.challenges,
    'category_ids', coalesce((select jsonb_agg(category_id) from public.event_impact_categories where event_id = v_record.event_id), '[]'::jsonb),
    'sdg_ids', coalesce((select jsonb_agg(sdg_id) from public.event_sdg_mappings where event_id = v_record.event_id), '[]'::jsonb)
  );
  v_new := jsonb_build_object(
    'participant_count', coalesce((p_proposed_values->>'participant_count')::integer, v_record.participant_count),
    'volunteer_count', coalesce((p_proposed_values->>'volunteer_count')::integer, v_record.volunteer_count),
    'volunteer_hours', coalesce((p_proposed_values->>'volunteer_hours')::numeric, v_record.volunteer_hours),
    'beneficiary_count', coalesce((p_proposed_values->>'beneficiary_count')::integer, v_record.beneficiary_count),
    'direct_beneficiary_count', coalesce((p_proposed_values->>'direct_beneficiary_count')::integer, v_record.direct_beneficiary_count),
    'indirect_beneficiary_count', coalesce((p_proposed_values->>'indirect_beneficiary_count')::integer, v_record.indirect_beneficiary_count),
    'budget_used', coalesce((p_proposed_values->>'budget_used')::numeric, v_record.budget_used),
    'donation_amount', coalesce((p_proposed_values->>'donation_amount')::numeric, v_record.donation_amount),
    'impact_summary', coalesce(p_proposed_values->>'impact_summary', v_record.impact_summary),
    'success_notes', coalesce(p_proposed_values->>'success_notes', v_record.success_notes),
    'challenges', coalesce(p_proposed_values->>'challenges', v_record.challenges),
    'category_ids', coalesce(p_proposed_values->'category_ids', v_old->'category_ids'),
    'sdg_ids', coalesce(p_proposed_values->'sdg_ids', v_old->'sdg_ids')
  );
  if (v_new->>'participant_count')::integer < (v_new->>'volunteer_count')::integer
    or least((v_new->>'beneficiary_count')::integer, (v_new->>'direct_beneficiary_count')::integer, (v_new->>'indirect_beneficiary_count')::integer) < 0
    or (v_new->>'beneficiary_count')::integer < (v_new->>'direct_beneficiary_count')::integer + (v_new->>'indirect_beneficiary_count')::integer
    or (v_new->>'participant_count')::integer < 0 or (v_new->>'volunteer_count')::integer < 0
    or (v_new->>'volunteer_hours')::numeric < 0 or (v_new->>'budget_used')::numeric < 0 or (v_new->>'donation_amount')::numeric < 0
    or length(btrim(coalesce(v_new->>'impact_summary', ''))) < 10 then raise exception 'Proposed impact values are invalid' using errcode = '22023';
  end if;
  if jsonb_typeof(v_new->'category_ids') <> 'array' or jsonb_typeof(v_new->'sdg_ids') <> 'array' then raise exception 'Correction mappings must be arrays' using errcode = '22023'; end if;
  if exists (select 1 from jsonb_array_elements_text(v_new->'category_ids') value where not exists (select 1 from public.impact_categories where id = value::uuid))
    or exists (select 1 from jsonb_array_elements_text(v_new->'sdg_ids') value where not exists (select 1 from public.sdg_goals where id = value::uuid)) then
    raise exception 'Correction category or SDG mapping is invalid' using errcode = '22023';
  end if;
  insert into public.impact_correction_requests (impact_record_id, requested_by, reason, old_value_snapshot, new_value_snapshot)
  values (p_impact_record_id, v_actor, btrim(p_reason), v_old, v_new) returning id into v_request;
  perform public.write_club_audit_log('IMPACT_CORRECTION_REQUESTED', 'impact_correction_request', v_request, null,
    jsonb_build_object('impact_record_id', p_impact_record_id, 'event_id', v_record.event_id, 'reason', btrim(p_reason)));
  return v_request;
end;
$$;

create or replace function public.review_impact_correction_request(p_request_id uuid, p_decision text, p_reason text)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_request public.impact_correction_requests%rowtype; v_record public.event_impact_records%rowtype; v_new jsonb;
begin
  select * into v_request from public.impact_correction_requests where id = p_request_id for update;
  if not found then raise exception 'Correction request not found' using errcode = 'P0002'; end if;
  select * into v_record from public.event_impact_records where id = v_request.impact_record_id for update;
  if v_actor is null or not public.can_access_impact('impact.verify', v_record.event_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_actor = v_request.requested_by then raise exception 'Correction requests cannot be self-approved' using errcode = '42501'; end if;
  if v_request.status <> 'pending' then raise exception 'Correction request is already reviewed' using errcode = '55000'; end if;
  if p_decision not in ('approved', 'rejected') then raise exception 'Correction decision is invalid' using errcode = '22023'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'Review reason must contain at least 5 characters' using errcode = '22023'; end if;
  v_new := v_request.new_value_snapshot;
  if p_decision = 'approved' then
    perform set_config('uiussc.impact_lifecycle_action', 'approved_correction', true);
    update public.event_impact_records set
      participant_count = (v_new->>'participant_count')::integer, volunteer_count = (v_new->>'volunteer_count')::integer,
      volunteer_hours = (v_new->>'volunteer_hours')::numeric, beneficiary_count = (v_new->>'beneficiary_count')::integer,
      direct_beneficiary_count = (v_new->>'direct_beneficiary_count')::integer,
      indirect_beneficiary_count = (v_new->>'indirect_beneficiary_count')::integer,
      budget_used = (v_new->>'budget_used')::numeric, donation_amount = (v_new->>'donation_amount')::numeric,
      impact_summary = v_new->>'impact_summary', success_notes = nullif(v_new->>'success_notes', ''), challenges = nullif(v_new->>'challenges', '')
    where id = v_record.id;
    delete from public.event_impact_categories where event_id = v_record.event_id;
    insert into public.event_impact_categories(event_id, category_id)
    select v_record.event_id, value::uuid from jsonb_array_elements_text(v_new->'category_ids') value;
    delete from public.event_sdg_mappings where event_id = v_record.event_id;
    insert into public.event_sdg_mappings(event_id, sdg_id)
    select v_record.event_id, value::uuid from jsonb_array_elements_text(v_new->'sdg_ids') value;
  end if;
  update public.impact_correction_requests set status = p_decision, reviewed_by = v_actor, reviewed_at = now(), review_reason = btrim(p_reason) where id = p_request_id;
  perform public.write_club_audit_log(
    case when p_decision = 'approved' then 'IMPACT_CORRECTION_APPROVED' else 'IMPACT_CORRECTION_REJECTED' end,
    'impact_correction_request', p_request_id, null,
    jsonb_build_object('impact_record_id', v_record.id, 'event_id', v_record.event_id, 'reason', btrim(p_reason))
  );
  return p_decision;
end;
$$;

create or replace function public.get_impact_quality_dashboard(p_year integer)
returns jsonb language plpgsql stable security definer set search_path = public, auth, pg_temp as $$
declare v_result jsonb;
begin
  if not public.can_access_impact('impact.view', null) then raise exception 'Not authorized to view impact quality' using errcode = '42501'; end if;
  if p_year not between 2000 and 2200 then raise exception 'Reporting year is invalid' using errcode = '22023'; end if;
  with eligible_events as (
    select event.id, event.title, event.event_date,
      coalesce((select string_agg(distinct department.name, ', ' order by department.name)
        from public.event_department_assignments assignment join public.club_departments department on department.id = assignment.department_id
        where assignment.event_id = event.id and assignment.assignment_status <> 'cancelled'), 'Unassigned') responsible_departments
    from public.events event left join public.club_event_operations operation on operation.event_id = event.id
    where extract(year from event.event_date)::integer = p_year
      and event.status not in ('cancelled', 'archived') and (event.status = 'completed' or operation.operational_status = 'completed')
  ), quality_records as (
    select event.id event_id, record.id impact_record_id, record.status, record.submitted_at,
      submitter.full_name submitted_by, public.get_impact_completeness(record.id) completeness
    from eligible_events event join public.event_impact_records record on record.event_id = event.id
    left join public.volunteer_profiles submitter on submitter.id = record.submitted_by
  ), readiness as (
    select count(*) total_events,
      count(*) filter (where qr.impact_record_id is null) missing_records,
      count(*) filter (where qr.impact_record_id is not null and qr.status not in ('verified', 'published')) unverified_records,
      count(*) filter (where qr.status in ('verified', 'published')) ready_records
    from eligible_events event left join quality_records qr on qr.event_id = event.id
  ), correction_counts as (
    select count(*) filter (where correction.status = 'pending') pending_corrections,
      count(*) total_corrections
    from public.impact_correction_requests correction
    join public.event_impact_records record on record.id = correction.impact_record_id
    join public.events event on event.id = record.event_id
    where extract(year from event.event_date)::integer = p_year
  )
  select jsonb_build_object(
    'year', p_year,
    'period', coalesce((select jsonb_build_object('id', id, 'status', status, 'reviewedAt', reviewed_at, 'finalizedAt', finalized_at)
      from public.impact_reporting_periods where reporting_year = p_year), jsonb_build_object('id', null, 'status', 'draft', 'reviewedAt', null, 'finalizedAt', null)),
    'overview', (select jsonb_build_object(
      'totalEvents', readiness.total_events,
      'completeImpactRecords', readiness.ready_records,
      'pendingVerification', readiness.unverified_records,
      'missingImpactRecords', readiness.missing_records,
      'correctionRequests', correction_counts.total_corrections,
      'dataCompletionPercentage', case when readiness.total_events > 0 then round((
        select coalesce(sum((qr.completeness->>'score')::numeric), 0) from eligible_events event left join quality_records qr on qr.event_id = event.id
      ) / readiness.total_events, 2) else 0 end,
      'readinessPercentage', case when readiness.total_events > 0 then round(readiness.ready_records::numeric * 100 / readiness.total_events, 2) else 0 end,
      'pendingCorrections', correction_counts.pending_corrections
    ) from readiness cross join correction_counts),
    'missingEvents', coalesce((select jsonb_agg(jsonb_build_object(
      'eventId', event.id, 'eventName', event.title, 'eventDate', event.event_date,
      'responsibleDepartment', event.responsible_departments
    ) order by event.event_date desc) from eligible_events event left join quality_records qr on qr.event_id = event.id where qr.impact_record_id is null), '[]'::jsonb),
    'verificationQueue', coalesce((select jsonb_agg(jsonb_build_object(
      'impactRecordId', qr.impact_record_id, 'eventId', event.id, 'eventName', event.title,
      'eventDate', event.event_date, 'submittedBy', qr.submitted_by, 'submittedAt', qr.submitted_at,
      'status', qr.status, 'completenessScore', (qr.completeness->>'score')::integer,
      'requiredComplete', (qr.completeness->>'requiredComplete')::boolean
    ) order by qr.submitted_at nulls last) from quality_records qr join eligible_events event on event.id = qr.event_id
      where qr.status in ('submitted', 'under_review', 'correction_required', 'rejected')), '[]'::jsonb),
    'correctionRequests', coalesce((select jsonb_agg(jsonb_build_object(
      'id', correction.id, 'impactRecordId', correction.impact_record_id, 'eventId', event.id,
      'eventName', event.title, 'requestedBy', requester.full_name, 'reason', correction.reason,
      'status', correction.status, 'createdAt', correction.created_at, 'reviewedBy', reviewer.full_name,
      'reviewedAt', correction.reviewed_at, 'reviewReason', correction.review_reason
    ) order by correction.created_at desc)
      from public.impact_correction_requests correction
      join public.event_impact_records record on record.id = correction.impact_record_id
      join public.events event on event.id = record.event_id
      join public.volunteer_profiles requester on requester.id = correction.requested_by
      left join public.volunteer_profiles reviewer on reviewer.id = correction.reviewed_by
      where extract(year from event.event_date)::integer = p_year), '[]'::jsonb),
    'issues', (select jsonb_build_object(
      'missingImpactRecords', readiness.missing_records,
      'unverifiedRecords', readiness.unverified_records,
      'pendingCorrections', correction_counts.pending_corrections
    ) from readiness cross join correction_counts)
  ) into v_result;
  return v_result;
end;
$$;

create or replace function public.transition_impact_reporting_period(p_year integer, p_status text, p_reason text)
returns text language plpgsql security definer set search_path = public, auth, pg_temp as $$
declare v_actor uuid := public.current_volunteer_profile_id(); v_period public.impact_reporting_periods%rowtype; v_quality jsonb; v_action text;
begin
  if v_actor is null or not public.can_access_impact('impact.verify', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if p_year not between 2000 and 2200 or p_status not in ('draft', 'reviewed', 'finalized') then raise exception 'Reporting period transition is invalid' using errcode = '22023'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'Transition reason must contain at least 5 characters' using errcode = '22023'; end if;
  select * into v_period from public.impact_reporting_periods where reporting_year = p_year for update;
  if not found then
    insert into public.impact_reporting_periods(reporting_year, created_by) values (p_year, v_actor) returning * into v_period;
  end if;
  if v_period.status = 'finalized' then raise exception 'Finalized reporting periods cannot be reopened normally' using errcode = '55000'; end if;
  if not ((v_period.status = 'draft' and p_status = 'reviewed') or (v_period.status = 'reviewed' and p_status in ('draft', 'finalized'))) then
    raise exception 'Reporting period transition is not allowed' using errcode = '55000';
  end if;
  if p_status in ('reviewed', 'finalized') then
    v_quality := public.get_impact_quality_dashboard(p_year);
    if (v_quality #>> '{issues,missingImpactRecords}')::integer > 0
      or (v_quality #>> '{issues,unverifiedRecords}')::integer > 0
      or (v_quality #>> '{issues,pendingCorrections}')::integer > 0 then
      raise exception 'Reporting period is not ready for review or finalization' using errcode = '55000';
    end if;
  end if;
  update public.impact_reporting_periods set
    status = p_status,
    reviewed_by = case when p_status in ('reviewed', 'finalized') then coalesce(reviewed_by, v_actor) else null end,
    reviewed_at = case when p_status in ('reviewed', 'finalized') then coalesce(reviewed_at, now()) else null end,
    finalized_by = case when p_status = 'finalized' then v_actor else null end,
    finalized_at = case when p_status = 'finalized' then now() else null end,
    reason = btrim(p_reason)
  where id = v_period.id;
  v_action := case when p_status = 'finalized' then 'IMPACT_FINALIZED' when p_status = 'reviewed' then 'IMPACT_REPORTING_PERIOD_REVIEWED' else 'IMPACT_REPORTING_PERIOD_REOPENED' end;
  perform public.write_club_audit_log(v_action, 'impact_reporting_period', v_period.id, null,
    jsonb_build_object('year', p_year, 'status', p_status, 'reason', btrim(p_reason)));
  return p_status;
end;
$$;

revoke all on function public.guard_finalized_impact_period_change() from anon, authenticated, public;
revoke all on function public.is_event_impact_eligible(uuid) from anon, authenticated, public;
revoke all on function public.is_impact_period_finalized(uuid) from anon, authenticated, public;
revoke all on function public.assert_impact_normal_change_allowed(uuid) from anon, authenticated, public;
revoke all on function public.get_impact_completeness(uuid) from anon, public;
revoke all on function public.start_impact_verification(uuid) from anon, public;
revoke all on function public.request_impact_record_revision(uuid, text) from anon, public;
revoke all on function public.reopen_impact_record_for_revision(uuid) from anon, public;
revoke all on function public.create_impact_correction_request(uuid, text, jsonb) from anon, public;
revoke all on function public.review_impact_correction_request(uuid, text, text) from anon, public;
revoke all on function public.get_impact_quality_dashboard(integer) from anon, public;
revoke all on function public.transition_impact_reporting_period(integer, text, text) from anon, public;
grant execute on function public.get_impact_completeness(uuid) to authenticated;
grant execute on function public.start_impact_verification(uuid) to authenticated;
grant execute on function public.request_impact_record_revision(uuid, text) to authenticated;
grant execute on function public.reopen_impact_record_for_revision(uuid) to authenticated;
grant execute on function public.create_impact_correction_request(uuid, text, jsonb) to authenticated;
grant execute on function public.review_impact_correction_request(uuid, text, text) to authenticated;
grant execute on function public.get_impact_quality_dashboard(integer) to authenticated;
grant execute on function public.transition_impact_reporting_period(integer, text, text) to authenticated;

