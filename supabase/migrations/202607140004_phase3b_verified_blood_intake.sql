-- Phase 3B: verified UIU account blood intake.
-- Operational Blood Support authorization and workflow tables remain unchanged.

alter table public.blood_requests
  add column if not exists requester_auth_user_id uuid references auth.users(id) on delete restrict;

create index if not exists blood_requests_requester_created_idx
  on public.blood_requests (requester_auth_user_id, created_at desc)
  where requester_auth_user_id is not null;

comment on column public.blood_requests.requester_auth_user_id is
  'Verified Supabase Auth identity that submitted the request. Never sourced from form input.';

create or replace function public.submit_public_blood_request(
  p_requester_name text,
  p_phone text,
  p_email text,
  p_blood_group text,
  p_units_requested integer,
  p_needed_at timestamptz,
  p_hospital_name text,
  p_hospital_area text,
  p_district text,
  p_urgency text,
  p_patient_reference text default null,
  p_requester_relationship text default null
)
returns table(blood_request_id uuid, public_reference_code text, request_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := auth.uid();
  v_auth_user auth.users%rowtype;
  v_application public.membership_applications%rowtype;
  v_request public.blood_requests%rowtype;
  v_enabled boolean;
  v_priority text;
  v_hour_count integer;
  v_day_count integer;
begin
  -- Identity parameters remain for client compatibility but are intentionally ignored.
  if v_actor is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select * into v_auth_user from auth.users where id = v_actor;

  if not found
    or v_auth_user.email_confirmed_at is null
    or v_auth_user.phone_confirmed_at is null
    or nullif(btrim(coalesce(v_auth_user.email, '')), '') is null
    or nullif(btrim(coalesce(v_auth_user.phone, '')), '') is null then
    raise exception 'Verified UIU email and phone are required' using errcode = '42501';
  end if;

  if not public.is_registration_email_allowed(v_auth_user.email) then
    raise exception 'Official UIU email required' using errcode = '42501';
  end if;

  select * into v_application
  from public.membership_applications application
  where application.auth_user_id = v_actor
    and application.registration_type is not null
  order by application.submitted_at desc
  limit 1
  for share;

  if not found
    or v_application.status <> 'approved'
    or v_application.email_verified_at is null
    or v_application.phone_verified_at is null then
    raise exception 'Approved UIUSSC account required' using errcode = '42501';
  end if;

  if lower(btrim(v_application.email)) <> lower(btrim(v_auth_user.email))
    or regexp_replace(coalesce(v_application.phone, ''), '[^0-9+]', '', 'g')
      <> regexp_replace(coalesce(v_auth_user.phone, ''), '[^0-9+]', '', 'g') then
    raise exception 'Verified contact details do not match registration' using errcode = '42501';
  end if;

  if v_application.registration_type = 'ui_student' then
    if v_application.prior_membership_status <> 'not_club_member'
      or v_application.volunteer_profile_id is not null
      or exists (select 1 from public.volunteer_profiles profile where profile.auth_user_id = v_actor) then
      raise exception 'Invalid UIU Student account state' using errcode = '42501';
    end if;
  elsif v_application.registration_type in ('general_member', 'panel_member') then
    if v_application.volunteer_profile_id is null or not exists (
      select 1
      from public.volunteer_profiles profile
      where profile.id = v_application.volunteer_profile_id
        and profile.auth_user_id = v_actor
        and profile.account_status = 'approved'
        and profile.onboarding_status = 'approved'
        and profile.archived_at is null
    ) then
      raise exception 'Approved club member account required' using errcode = '42501';
    end if;
  else
    raise exception 'Unsupported account type' using errcode = '42501';
  end if;

  select coalesce((setting_value)::boolean, false) into v_enabled
  from public.blood_support_settings
  where setting_key = 'public_request_intake_enabled' and is_active = true;

  if not coalesce(v_enabled, false) then
    raise exception 'Blood request intake is currently closed' using errcode = '42501';
  end if;

  if p_blood_group not in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-') then
    raise exception 'Invalid blood group' using errcode = '22023';
  end if;
  if p_units_requested < 1 or p_units_requested > 8 then
    raise exception 'Invalid unit count' using errcode = '22023';
  end if;
  if p_urgency not in ('normal', 'urgent', 'critical', 'emergency') then
    raise exception 'Invalid priority' using errcode = '22023';
  end if;
  if p_needed_at < now() - interval '15 minutes' or p_needed_at > now() + interval '90 days' then
    raise exception 'Required date must be within the next 90 days' using errcode = '22023';
  end if;
  if length(btrim(coalesce(p_hospital_name, ''))) not between 2 and 160
    or length(btrim(coalesce(p_hospital_area, ''))) > 160
    or length(btrim(coalesce(p_district, ''))) > 160
    or length(btrim(coalesce(p_patient_reference, ''))) > 160
    or length(btrim(coalesce(p_requester_relationship, ''))) > 160 then
    raise exception 'Invalid request details' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_actor::text, 0));

  if exists (
    select 1
    from public.blood_requests request
    where request.requester_auth_user_id = v_actor
      and request.created_at >= now() - interval '15 minutes'
      and request.request_status not in ('rejected', 'cancelled', 'expired', 'archived')
      and request.blood_group = p_blood_group
      and request.units_requested = p_units_requested
      and lower(btrim(request.hospital_name)) = lower(btrim(p_hospital_name))
      and date_trunc('minute', request.needed_at) = date_trunc('minute', p_needed_at)
      and lower(btrim(coalesce(request.patient_reference, ''))) = lower(btrim(coalesce(p_patient_reference, '')))
  ) then
    raise exception 'A similar blood request was already submitted recently' using errcode = 'P0001';
  end if;

  select count(*) into v_hour_count
  from public.blood_requests request
  where request.requester_auth_user_id = v_actor
    and request.created_at >= now() - interval '1 hour';

  select count(*) into v_day_count
  from public.blood_requests request
  where request.requester_auth_user_id = v_actor
    and request.created_at >= now() - interval '24 hours';

  if v_hour_count >= 3 or v_day_count >= 8 then
    raise exception 'Blood request submission limit reached' using errcode = 'P0001';
  end if;

  v_priority := case p_urgency when 'emergency' then 'critical' else p_urgency end;

  insert into public.blood_requests (
    requester_auth_user_id, blood_group, units_requested, urgency, priority,
    hospital_name, hospital_area, district, needed_at, request_status,
    patient_reference, requester_relationship, source
  ) values (
    v_actor, p_blood_group, p_units_requested,
    case v_priority when 'critical' then 'emergency' else v_priority end,
    v_priority, btrim(p_hospital_name), nullif(btrim(coalesce(p_hospital_area, '')), ''),
    nullif(btrim(coalesce(p_district, '')), ''), p_needed_at, 'submitted',
    nullif(btrim(coalesce(p_patient_reference, '')), ''),
    nullif(btrim(coalesce(p_requester_relationship, '')), ''), 'public_request'
  ) returning * into v_request;

  insert into public.blood_request_contacts (
    blood_request_id, requester_name, phone, normalized_phone, email, normalized_email
  ) values (
    v_request.id, btrim(v_application.full_name), btrim(v_auth_user.phone),
    regexp_replace(btrim(v_auth_user.phone), '\D', '', 'g'),
    lower(btrim(v_auth_user.email)), lower(btrim(v_auth_user.email))
  );

  insert into public.blood_request_status_history (
    blood_request_id, previous_status, new_status, reason, metadata
  ) values (
    v_request.id, null, 'submitted', 'Verified UIU account blood request submitted',
    jsonb_build_object('event', 'BLOOD_REQUEST_CREATED', 'identity_source', 'auth.uid')
  );

  perform public.write_club_audit_log(
    'BLOOD_REQUEST_CREATED', 'blood_request', v_request.id, public.blood_department_id(),
    jsonb_build_object(
      'public_reference_code', v_request.public_reference_code,
      'priority', v_priority,
      'requester_auth_user_id', v_actor,
      'account_type', v_application.registration_type,
      'identity_verified', true
    )
  );

  return query select v_request.id, v_request.public_reference_code, v_request.request_status;
end;
$$;

revoke all on function public.submit_public_blood_request(
  text, text, text, text, integer, timestamptz, text, text, text, text, text, text
) from anon, public;

grant execute on function public.submit_public_blood_request(
  text, text, text, text, integer, timestamptz, text, text, text, text, text, text
) to authenticated;

select public.write_club_audit_log(
  'blood_support.phase3b_verified_intake_ready', 'blood_support', null,
  public.blood_department_id(),
  jsonb_build_object(
    'phase', '3B',
    'anonymous_intake_removed', true,
    'verified_identity_required', true,
    'rate_limiting_enabled', true,
    'duplicate_detection_enabled', true
  )
);
