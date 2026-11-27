-- Phase 4: stricter verified self-service Blood Support abuse controls.
-- This trigger only applies to Auth-linked public_request intake rows.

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
      and request.request_status in (
        'submitted', 'under_review', 'approved', 'matching', 'partially_fulfilled'
      )
      and request.blood_group = new.blood_group
      and request.units_requested = new.units_requested
      and lower(btrim(request.hospital_name)) = lower(btrim(new.hospital_name))
      and date_trunc('minute', request.needed_at) = date_trunc('minute', new.needed_at)
      and lower(btrim(coalesce(request.patient_reference, '')))
        = lower(btrim(coalesce(new.patient_reference, '')))
  ) then
    raise exception 'You already have an active matching blood request' using errcode = 'P0001';
  end if;

  select count(*) into v_hour_count
  from public.blood_requests request
  where request.requester_auth_user_id = new.requester_auth_user_id
    and request.created_at >= now() - interval '1 hour';

  if v_hour_count >= 1 then
    raise exception 'Only one blood request can be submitted per hour' using errcode = 'P0001';
  end if;

  select count(*) into v_day_count
  from public.blood_requests request
  where request.requester_auth_user_id = new.requester_auth_user_id
    and request.created_at >= now() - interval '24 hours';

  if v_day_count >= 2 then
    raise exception 'Only two blood requests can be submitted per day' using errcode = 'P0001';
  end if;

  return new;
end;
$$;

drop trigger if exists enforce_verified_blood_request_limits_before_insert
on public.blood_requests;

create trigger enforce_verified_blood_request_limits_before_insert
before insert on public.blood_requests
for each row execute function public.enforce_verified_blood_request_limits();

revoke all on function public.enforce_verified_blood_request_limits() from anon, authenticated, public;

select public.write_club_audit_log(
  'blood_support.phase4_member_intake_limits_ready',
  'blood_support',
  null,
  public.blood_department_id(),
  jsonb_build_object(
    'phase', '4',
    'hourly_limit', 1,
    'daily_limit', 2,
    'active_duplicate_blocking', true
  )
);
