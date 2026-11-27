-- Automated Blood Support System.
-- Extends the existing BB-1/BB-2/Phase 3B Blood Support architecture without exposing donor operations publicly.

create table if not exists public.blood_request_audit_logs (
  id uuid primary key default gen_random_uuid(),
  blood_request_id uuid references public.blood_requests(id) on delete restrict,
  actor_auth_user_id uuid references auth.users(id) on delete set null,
  actor_profile_id uuid references public.volunteer_profiles(id) on delete set null,
  action text not null,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint blood_request_audit_logs_action_check check (action ~ '^[A-Z0-9_.]+$'),
  constraint blood_request_audit_logs_no_sensitive_detail check (
    not (detail ? 'phone')
    and not (detail ? 'email')
    and not (detail ? 'token')
    and not (detail ? 'secret')
    and not (detail ? 'service_role_key')
  )
);

create index if not exists blood_request_audit_logs_request_time_idx
  on public.blood_request_audit_logs (blood_request_id, created_at desc);
create index if not exists blood_request_audit_logs_action_time_idx
  on public.blood_request_audit_logs (action, created_at desc);

create table if not exists public.blood_donor_batch_runs (
  id uuid primary key default gen_random_uuid(),
  blood_request_id uuid not null references public.blood_requests(id) on delete restrict,
  batch_number integer not null,
  requested_size integer not null,
  assigned_count integer not null default 0,
  requested_by uuid references public.volunteer_profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  notes text,
  constraint blood_donor_batch_runs_batch_check check (batch_number > 0),
  constraint blood_donor_batch_runs_size_check check (requested_size > 0 and requested_size <= 5),
  constraint blood_donor_batch_runs_count_check check (assigned_count >= 0 and assigned_count <= requested_size)
);

create unique index if not exists blood_donor_batch_runs_request_batch_idx
  on public.blood_donor_batch_runs (blood_request_id, batch_number);

alter table public.blood_requests
  add column if not exists closed_by_auth_user_id uuid references auth.users(id) on delete set null,
  add column if not exists closed_by_profile_id uuid references public.volunteer_profiles(id) on delete set null,
  add column if not exists closed_at timestamptz;

create index if not exists blood_requests_requester_status_idx
  on public.blood_requests (requester_auth_user_id, request_status, created_at desc)
  where requester_auth_user_id is not null;

create or replace function public.write_blood_request_audit(
  p_request_id uuid,
  p_action text,
  p_detail jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_log_id uuid;
begin
  insert into public.blood_request_audit_logs (
    blood_request_id,
    actor_auth_user_id,
    actor_profile_id,
    action,
    detail
  ) values (
    p_request_id,
    auth.uid(),
    public.current_volunteer_profile_id(),
    upper(btrim(p_action)),
    coalesce(p_detail, '{}'::jsonb)
  ) returning id into v_log_id;

  return v_log_id;
end;
$$;

create or replace function public.is_verified_blood_requester()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from auth.users account
      where account.id = auth.uid()
        and account.email_confirmed_at is not null
        and account.phone_confirmed_at is not null
        and public.is_registration_email_allowed(account.email)
    )
    and exists (
      select 1
      from public.membership_applications application
      where application.auth_user_id = auth.uid()
        and application.registration_type in ('ui_student', 'general_member', 'panel_member')
        and application.status = 'approved'
        and application.email_verified_at is not null
        and application.phone_verified_at is not null
    )
$$;

create or replace function public.is_own_blood_request(p_request_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.blood_requests request
      where request.id = p_request_id
        and request.requester_auth_user_id = auth.uid()
    )
$$;

create or replace function public.is_core_panel_or_super_admin()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.has_active_platform_role('super_admin')
    or exists (
      select 1
      from public.volunteer_club_positions assignment
      join public.club_positions position on position.id = assignment.club_position_id
      join public.volunteer_profiles profile on profile.id = assignment.volunteer_profile_id
      where assignment.volunteer_profile_id = public.current_volunteer_profile_id()
        and assignment.status = 'active'
        and position.is_core_panel = true
        and position.status = 'active'
        and position.archived_at is null
        and profile.account_status = 'approved'
        and profile.onboarding_status = 'approved'
        and profile.archived_at is null
    )
$$;

-- Phase 4 previously tightened this to 1/hour and 2/day. The automated system uses the requested 3/hour and 8/day.
create or replace function public.enforce_verified_blood_request_limits()
returns trigger
language plpgsql
set search_path = public, auth, pg_temp
as $$
declare
  v_hour_count integer;
  v_day_count integer;
begin
  if new.source <> 'public_request' or new.requester_auth_user_id is null then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(new.requester_auth_user_id::text, 0));

  if exists (
    select 1
    from public.blood_requests request
    where request.requester_auth_user_id = new.requester_auth_user_id
      and request.request_status in ('submitted', 'under_review', 'approved', 'matching', 'partially_fulfilled')
      and request.blood_group = new.blood_group
      and request.units_requested = new.units_requested
      and lower(btrim(request.hospital_name)) = lower(btrim(new.hospital_name))
      and date_trunc('minute', request.needed_at) = date_trunc('minute', new.needed_at)
      and lower(btrim(coalesce(request.patient_reference, ''))) = lower(btrim(coalesce(new.patient_reference, '')))
  ) then
    raise exception 'You already have an active matching blood request' using errcode = 'P0001';
  end if;

  select count(*) into v_hour_count
  from public.blood_requests request
  where request.requester_auth_user_id = new.requester_auth_user_id
    and request.created_at >= now() - interval '1 hour';

  if v_hour_count >= 3 then
    raise exception 'Blood request hourly limit reached' using errcode = 'P0001';
  end if;

  select count(*) into v_day_count
  from public.blood_requests request
  where request.requester_auth_user_id = new.requester_auth_user_id
    and request.created_at >= now() - interval '24 hours';

  if v_day_count >= 8 then
    raise exception 'Blood request daily limit reached' using errcode = 'P0001';
  end if;

  return new;
end;
$$;

create or replace function public.submit_blood_request(
  p_blood_group text,
  p_quantity integer,
  p_urgency text,
  p_location text,
  p_notes text default null
)
returns table(blood_request_id uuid, public_reference_code text, request_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_row record;
  v_needed_at timestamptz := now() + interval '3 hours';
  v_priority text := lower(btrim(coalesce(p_urgency, 'normal')));
begin
  if v_priority = 'critical' then
    v_priority := 'emergency';
  end if;

  select * into v_row
  from public.submit_public_blood_request(
    '', '', '', p_blood_group, p_quantity, v_needed_at,
    p_location, p_location, null, v_priority, p_notes, 'Self or UIU community request'
  );

  perform public.write_blood_request_audit(
    v_row.blood_request_id,
    'BLOOD_REQUEST_SUBMITTED',
    jsonb_build_object('source_rpc', 'submit_blood_request', 'quantity', p_quantity, 'urgency', p_urgency)
  );

  return query select v_row.blood_request_id, v_row.public_reference_code, v_row.request_status;
end;
$$;

create or replace function public.get_my_blood_requests()
returns table(
  blood_request_id uuid,
  public_reference_code text,
  blood_group text,
  quantity integer,
  urgency text,
  location text,
  notes text,
  request_status text,
  units_fulfilled integer,
  assigned_donor_count integer,
  active_batch_count integer,
  history jsonb,
  created_at timestamptz,
  updated_at timestamptz
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    request.id,
    request.public_reference_code,
    request.blood_group,
    request.units_requested,
    coalesce(request.priority, request.urgency),
    concat_ws(', ', request.hospital_name, request.hospital_area, request.district),
    request.patient_reference,
    request.request_status,
    request.units_fulfilled,
    (
      select count(*)::integer
      from public.blood_matches match
      where match.blood_request_id = request.id
        and match.match_status <> 'cancelled'
    ),
    (
      select count(*)::integer
      from public.blood_donor_batch_runs batch
      where batch.blood_request_id = request.id
    ),
    coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'status', history.new_status,
          'previousStatus', history.previous_status,
          'reason', history.reason,
          'changedAt', history.changed_at
        ) order by history.changed_at desc
      )
      from public.blood_request_status_history history
      where history.blood_request_id = request.id
    ), '[]'::jsonb),
    request.created_at,
    request.updated_at
  from public.blood_requests request
  where request.requester_auth_user_id = auth.uid()
    and public.is_verified_blood_requester()
  order by request.created_at desc
$$;

create or replace function public.update_my_blood_request(
  p_request_id uuid,
  p_blood_group text,
  p_quantity integer,
  p_urgency text,
  p_location text,
  p_notes text default null
)
returns table(blood_request_id uuid, request_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_request public.blood_requests%rowtype;
  v_blood_group text := upper(nullif(btrim(p_blood_group), ''));
  v_urgency text := lower(nullif(btrim(p_urgency), ''));
  v_location text := nullif(btrim(p_location), '');
  v_notes text := nullif(btrim(p_notes), '');
begin
  if not public.is_verified_blood_requester() then
    raise exception 'A verified UIU account is required to update this blood request' using errcode = '42501';
  end if;

  if v_blood_group not in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-') then
    raise exception 'Invalid blood group' using errcode = '22023';
  end if;

  if p_quantity is null or p_quantity < 1 or p_quantity > 8 then
    raise exception 'Quantity must be between 1 and 8 units' using errcode = '22023';
  end if;

  if v_urgency not in ('normal', 'urgent', 'critical') then
    raise exception 'Invalid urgency' using errcode = '22023';
  end if;

  if v_location is null or length(v_location) < 2 then
    raise exception 'Location is required' using errcode = '22023';
  end if;

  select * into v_request
  from public.blood_requests
  where id = p_request_id
  for update;

  if not found then
    raise exception 'Blood request not found' using errcode = 'P0002';
  end if;

  if v_request.requester_auth_user_id <> auth.uid() then
    raise exception 'Not authorized to update this blood request' using errcode = '42501';
  end if;

  if v_request.request_status not in ('submitted', 'under_review', 'approved', 'matching') then
    raise exception 'Closed or fulfilled blood requests cannot be edited' using errcode = '22023';
  end if;

  update public.blood_requests
  set blood_group = v_blood_group,
      units_requested = p_quantity,
      urgency = case when v_urgency = 'critical' then 'emergency' else v_urgency end,
      priority = v_urgency,
      hospital_name = v_location,
      hospital_area = null,
      district = null,
      patient_reference = v_notes,
      updated_at = now()
  where id = p_request_id
  returning * into v_request;

  perform public.write_blood_request_audit(
    p_request_id,
    'BLOOD_REQUEST_UPDATED_BY_REQUESTER',
    jsonb_build_object('blood_group', v_blood_group, 'quantity', p_quantity, 'urgency', v_urgency, 'notes_recorded', v_notes is not null)
  );

  return query select v_request.id, v_request.request_status;
end;
$$;

create or replace function public.get_suggested_donors(p_request_id uuid, p_limit integer default 20)
returns table(
  donor_profile_id uuid,
  display_name text,
  blood_group text,
  district text,
  area text,
  availability_status text,
  verification_status text,
  self_reported_last_donation_date date,
  previous_response text,
  previous_response_at timestamptz
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    donor.id,
    donor.display_name,
    donor.blood_group,
    donor.district,
    donor.area,
    donor.availability_status,
    donor.verification_status,
    donor.self_reported_last_donation_date,
    previous.match_status,
    previous.donor_response_at
  from public.blood_requests request
  join public.blood_donor_profiles donor on donor.blood_group = request.blood_group
  left join lateral (
    select match.match_status, coalesce(match.donor_response_at, match.updated_at, match.created_at) as donor_response_at
    from public.blood_matches match
    where match.donor_profile_id = donor.id
    order by coalesce(match.donor_response_at, match.updated_at, match.created_at) desc
    limit 1
  ) previous on true
  where request.id = p_request_id
    and public.can_manage_blood_matches()
    and donor.verification_status = 'verified'
    and donor.availability_status = 'available'
    and donor.consent_to_contact = true
    and donor.archived_at is null
    and not exists (
      select 1
      from public.blood_matches existing
      where existing.blood_request_id = p_request_id
        and existing.donor_profile_id = donor.id
        and existing.match_status in ('suggested', 'shortlisted', 'approved_for_contact', 'contacted', 'interested', 'confirmed')
    )
  order by
    case previous.match_status
      when 'confirmed' then 0
      when 'interested' then 1
      when 'completed' then 2
      when 'declined' then 5
      when 'unavailable' then 6
      else 3
    end,
    donor.self_reported_last_donation_date asc nulls first,
    donor.created_at asc
  limit least(greatest(coalesce(p_limit, 20), 1), 50)
$$;

create or replace function public.next_batch_donors(p_request_id uuid)
returns table(match_id uuid, donor_profile_id uuid, batch_number integer, donor_display_name text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_request public.blood_requests%rowtype;
  v_existing_count integer;
  v_batch_size integer;
  v_batch_number integer;
  v_run_id uuid;
  v_assigned_count integer := 0;
begin
  if v_actor is null or not public.can_manage_blood_matches() then
    raise exception 'Not authorized to manage blood donor batches' using errcode = '42501';
  end if;

  select * into v_request
  from public.blood_requests
  where id = p_request_id
  for update;

  if not found then
    raise exception 'Blood request not found' using errcode = 'P0002';
  end if;

  if v_request.request_status in ('fulfilled', 'cancelled', 'rejected', 'expired', 'archived') then
    raise exception 'Closed blood request cannot receive donor batches' using errcode = '22023';
  end if;

  select count(*) into v_existing_count
  from public.blood_matches match
  where match.blood_request_id = p_request_id
    and match.match_status <> 'cancelled';

  if v_existing_count >= 20 then
    raise exception 'Maximum donor batch limit reached for this request' using errcode = 'P0001';
  end if;

  v_batch_size := case when v_existing_count = 0 then 5 else 2 end;
  v_batch_size := least(v_batch_size, 20 - v_existing_count);

  select coalesce(max(batch_number), 0) + 1 into v_batch_number
  from public.blood_donor_batch_runs
  where blood_request_id = p_request_id;

  insert into public.blood_donor_batch_runs (blood_request_id, batch_number, requested_size, requested_by)
  values (p_request_id, v_batch_number, v_batch_size, v_actor)
  returning id into v_run_id;

  return query
  with suggestions as (
    select donor_profile_id, display_name
    from public.get_suggested_donors(p_request_id, v_batch_size)
  ), inserted as (
    insert into public.blood_matches (blood_request_id, donor_profile_id, match_status, suggested_by, notes)
    select p_request_id, suggestion.donor_profile_id, 'suggested', v_actor,
      format('Automated donor batch %s', v_batch_number)
    from suggestions suggestion
    on conflict (blood_request_id, donor_profile_id) where match_status in ('suggested', 'shortlisted', 'approved_for_contact', 'contacted', 'interested', 'confirmed')
    do nothing
    returning id, donor_profile_id
  )
  select inserted.id, inserted.donor_profile_id, v_batch_number, donor.display_name
  from inserted
  join public.blood_donor_profiles donor on donor.id = inserted.donor_profile_id;

  get diagnostics v_assigned_count = row_count;

  update public.blood_donor_batch_runs
  set assigned_count = v_assigned_count,
      notes = case when v_assigned_count = 0 then 'No matching available donors found.' else null end
  where id = v_run_id;

  if v_assigned_count > 0 and v_request.request_status in ('submitted', 'under_review', 'approved') then
    update public.blood_requests
    set request_status = 'matching'
    where id = p_request_id;

    insert into public.blood_request_status_history (blood_request_id, previous_status, new_status, changed_by, reason, metadata)
    values (p_request_id, v_request.request_status, 'matching', v_actor, 'Automated donor batch generated', jsonb_build_object('batch_number', v_batch_number, 'assigned_count', v_assigned_count));
  end if;

  perform public.write_blood_request_audit(
    p_request_id,
    case when v_assigned_count = 0 then 'BLOOD_DONOR_BATCH_EMPTY' else 'BLOOD_DONOR_BATCH_CREATED' end,
    jsonb_build_object('batch_number', v_batch_number, 'requested_size', v_batch_size, 'assigned_count', v_assigned_count)
  );

  perform public.write_club_audit_log(
    case when v_assigned_count = 0 then 'BLOOD_DONOR_BATCH_EMPTY' else 'BLOOD_DONOR_BATCH_CREATED' end,
    'blood_request', p_request_id, public.blood_department_id(),
    jsonb_build_object('batch_number', v_batch_number, 'requested_size', v_batch_size, 'assigned_count', v_assigned_count)
  );
end;
$$;

create or replace function public.update_donor_status(p_donor_id uuid, p_new_status text, p_reason text default null)
returns table(donor_profile_id uuid, availability_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_row record;
begin
  if p_new_status not in ('available', 'temporarily_unavailable', 'do_not_contact', 'unknown', 'unavailable') then
    raise exception 'Invalid donor availability status' using errcode = '22023';
  end if;

  select * into v_row
  from public.change_blood_donor_availability(p_donor_id, p_new_status, p_reason);

  perform public.write_blood_request_audit(null, 'BLOOD_DONOR_STATUS_UPDATED', jsonb_build_object('donor_profile_id', p_donor_id, 'new_status', p_new_status));
  return query select v_row.donor_profile_id, v_row.availability_status;
end;
$$;

create or replace function public.close_request(p_request_id uuid, p_reason text default null)
returns table(blood_request_id uuid, request_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor_profile uuid := public.current_volunteer_profile_id();
  v_request public.blood_requests%rowtype;
  v_previous_status text;
  v_reason text := coalesce(nullif(btrim(p_reason), ''), 'Closed by requester or authorized Blood Support staff');
begin
  select * into v_request
  from public.blood_requests
  where id = p_request_id
  for update;

  if not found then
    raise exception 'Blood request not found' using errcode = 'P0002';
  end if;

  if not (v_request.requester_auth_user_id = auth.uid() or public.can_manage_blood_requests()) then
    raise exception 'Not authorized to close this blood request' using errcode = '42501';
  end if;

  if v_request.request_status in ('fulfilled', 'cancelled', 'rejected', 'expired', 'archived') then
    return query select v_request.id, v_request.request_status;
    return;
  end if;

  v_previous_status := v_request.request_status;

  update public.blood_requests
  set request_status = 'cancelled',
      cancellation_reason = v_reason,
      closed_by_auth_user_id = auth.uid(),
      closed_by_profile_id = v_actor_profile,
      closed_at = now()
  where id = p_request_id
  returning * into v_request;

  insert into public.blood_request_status_history (blood_request_id, previous_status, new_status, changed_by, reason, metadata)
  values (p_request_id, v_previous_status, 'cancelled', v_actor_profile, v_reason, jsonb_build_object('closed_by_auth_user_id', auth.uid()));

  perform public.write_blood_request_audit(p_request_id, 'BLOOD_REQUEST_CLOSED', jsonb_build_object('reason_recorded', true));
  perform public.write_club_audit_log('BLOOD_REQUEST_CLOSED', 'blood_request', p_request_id, public.blood_department_id(), jsonb_build_object('reason_recorded', true));

  return query select v_request.id, v_request.request_status;
end;
$$;

create or replace function public.get_blood_support_kpi_dashboard()
returns jsonb
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select case when not public.is_core_panel_or_super_admin() then
    jsonb_build_object('authorized', false)
  else
    jsonb_build_object(
      'authorized', true,
      'totalRequests', (select count(*) from public.blood_requests where archived_at is null),
      'openRequests', (select count(*) from public.blood_requests where request_status in ('submitted', 'under_review', 'approved', 'matching', 'partially_fulfilled')),
      'fulfilledRequests', (select count(*) from public.blood_requests where request_status = 'fulfilled'),
      'activeDonors', (select count(*) from public.blood_donor_profiles where verification_status = 'verified' and availability_status = 'available' and archived_at is null),
      'donorResponseRate', coalesce((
        select round((count(*) filter (where match_status in ('interested', 'confirmed', 'completed'))::numeric / nullif(count(*), 0)) * 100, 2)
        from public.blood_matches
      ), 0),
      'averageFulfillmentHours', coalesce((
        select round(avg(extract(epoch from (fulfilled.changed_at - request.created_at)) / 3600), 2)
        from public.blood_requests request
        join lateral (
          select changed_at
          from public.blood_request_status_history history
          where history.blood_request_id = request.id and history.new_status = 'fulfilled'
          order by changed_at desc
          limit 1
        ) fulfilled on true
      ), 0),
      'fulfillmentRate', coalesce((
        select round(((count(*) filter (where request_status = 'fulfilled'))::numeric / nullif(count(*), 0)) * 100, 2)
        from public.blood_requests
        where archived_at is null
      ), 0),
      'bloodGroupDemand', coalesce((
        select jsonb_object_agg(blood_group, requested_units)
        from (
          select blood_group, sum(units_requested)::integer as requested_units
          from public.blood_requests
          where archived_at is null
          group by blood_group
          order by blood_group
        ) demand
      ), '{}'::jsonb),
      'monthlyTrends', coalesce((
        select jsonb_agg(jsonb_build_object('month', month_key, 'requests', request_count, 'fulfilled', fulfilled_count) order by month_key)
        from (
          select to_char(date_trunc('month', created_at), 'YYYY-MM') as month_key,
                 count(*)::integer as request_count,
                 count(*) filter (where request_status = 'fulfilled')::integer as fulfilled_count
          from public.blood_requests
          where archived_at is null
          group by date_trunc('month', created_at)
          order by date_trunc('month', created_at) desc
          limit 12
        ) monthly
      ), '[]'::jsonb),
      'generatedAt', now()
    )
  end
$$;

alter table public.blood_request_audit_logs enable row level security;
alter table public.blood_donor_batch_runs enable row level security;

revoke all on table public.blood_request_audit_logs from anon, authenticated;
revoke all on table public.blood_donor_batch_runs from anon, authenticated;
grant select on table public.blood_request_audit_logs to authenticated;
grant select on table public.blood_donor_batch_runs to authenticated;

drop policy if exists "Blood staff can read blood request audit logs" on public.blood_request_audit_logs;
create policy "Blood staff can read blood request audit logs"
on public.blood_request_audit_logs
for select to authenticated
using (public.can_view_blood_operations());

drop policy if exists "Blood staff can read donor batch runs" on public.blood_donor_batch_runs;
create policy "Blood staff can read donor batch runs"
on public.blood_donor_batch_runs
for select to authenticated
using (public.can_view_blood_operations());

drop policy if exists "Verified requester can read own blood requests" on public.blood_requests;
create policy "Verified requester can read own blood requests"
on public.blood_requests
for select to authenticated
using (requester_auth_user_id = auth.uid() and public.is_verified_blood_requester());

drop policy if exists "Verified requester can read own blood request history" on public.blood_request_status_history;
create policy "Verified requester can read own blood request history"
on public.blood_request_status_history
for select to authenticated
using (public.is_own_blood_request(blood_request_id) and public.is_verified_blood_requester());

revoke all on function public.write_blood_request_audit(uuid, text, jsonb) from anon, authenticated, public;
revoke all on function public.is_verified_blood_requester() from anon, public;
revoke all on function public.is_own_blood_request(uuid) from anon, public;
revoke all on function public.is_core_panel_or_super_admin() from anon, public;
revoke all on function public.submit_blood_request(text, integer, text, text, text) from anon, public;
revoke all on function public.get_my_blood_requests() from anon, public;
revoke all on function public.get_suggested_donors(uuid, integer) from anon, public;
revoke all on function public.next_batch_donors(uuid) from anon, public;
revoke all on function public.update_donor_status(uuid, text, text) from anon, public;
revoke all on function public.close_request(uuid, text) from anon, public;
revoke all on function public.get_blood_support_kpi_dashboard() from anon, public;

grant execute on function public.is_verified_blood_requester() to authenticated;
grant execute on function public.is_own_blood_request(uuid) to authenticated;
grant execute on function public.is_core_panel_or_super_admin() to authenticated;
grant execute on function public.submit_blood_request(text, integer, text, text, text) to authenticated;
grant execute on function public.get_my_blood_requests() to authenticated;
grant execute on function public.get_suggested_donors(uuid, integer) to authenticated;
grant execute on function public.next_batch_donors(uuid) to authenticated;
grant execute on function public.update_donor_status(uuid, text, text) to authenticated;
grant execute on function public.close_request(uuid, text) to authenticated;
revoke all on function public.update_my_blood_request(uuid, text, integer, text, text, text) from anon, public;
grant execute on function public.update_my_blood_request(uuid, text, integer, text, text, text) to authenticated;
grant execute on function public.get_blood_support_kpi_dashboard() to authenticated;

select public.write_club_audit_log(
  'blood_support.automated_system_ready',
  'blood_support',
  null,
  public.blood_department_id(),
  jsonb_build_object(
    'requester_tracking', true,
    'automated_batches', '5_then_2_until_20',
    'hourly_limit', 3,
    'daily_limit', 8,
    'public_donor_exposure', false
  )
);






