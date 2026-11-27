-- UIUSSC v2 / 003 donor self-service and donor intake
-- Donors manage themselves through a personal link (no password): correct details,
-- pause, give or withdraw consent, see how often their number was shared, report misuse.

create table private.donor_access_tokens (
  token_hash text primary key,
  donor_id uuid not null references private.donors (id) on delete cascade,
  expires_at timestamptz not null,
  created_at timestamptz not null,
  last_used_at timestamptz
);
create index donor_access_tokens_donor_idx on private.donor_access_tokens (donor_id);

create function private.token_hash(p_token text)
returns text language sql immutable set search_path = '' as $$
  select encode(sha256(convert_to(coalesce(p_token, ''), 'UTF8')), 'hex')
$$;

-- Returns the raw token once; only its hash is stored. Used by the link-sending job.
create function private.issue_donor_token(p_donor uuid, p_days integer default 30)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_token text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '');
begin
  insert into private.donor_access_tokens (token_hash, donor_id, expires_at, created_at)
  values (private.token_hash(v_token), p_donor, private.now() + make_interval(days => p_days), private.now());
  return v_token;
end;
$$;

create function private.donor_from_token(p_token text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid;
begin
  update private.donor_access_tokens t
  set last_used_at = private.now()
  where t.token_hash = private.token_hash(p_token) and t.expires_at > private.now()
  returning t.donor_id into v_donor;
  if v_donor is null then
    raise exception 'INVALID_LINK' using errcode = '42501',
      hint = 'This link has expired or is wrong. Ask the club for a new one.';
  end if;
  return v_donor;
end;
$$;

-- Adds a donor from an import, a fictional seed or self-registration.
-- Returns null when the number belongs to someone who withdrew.
create function private.add_donor(
  p_first_name text, p_blood_group text, p_phone text, p_email text, p_area_ids text[],
  p_last_donation_date date, p_consent_direct_share boolean, p_is_fictional boolean, p_source text
) returns uuid language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := private.normalize_bd_phone(p_phone);
  v_id uuid;
  v_now timestamptz := private.now();
  v_has_areas boolean := coalesce(array_length(p_area_ids, 1), 0) > 0;
begin
  if v_phone is null then
    raise exception 'INVALID_PHONE' using errcode = '22023';
  end if;
  if exists (select 1 from private.suppressed_phones where phone_hash = private.phone_hash(v_phone)) then
    return null;
  end if;
  if exists (select 1 from private.donor_contacts where phone_e164 = v_phone) then
    raise exception 'DUPLICATE_PHONE' using errcode = '23505';
  end if;

  insert into private.donors (first_name, blood_group, status, consent_direct_share, consent_at,
                              last_donation_date, unavailable_until, unavailable_reason, is_fictional, source,
                              created_at, updated_at)
  values (
    btrim(p_first_name), p_blood_group,
    case when p_consent_direct_share and v_has_areas then 'active' else 'pending_consent' end,
    coalesce(p_consent_direct_share, false) and v_has_areas,
    case when p_consent_direct_share and v_has_areas then v_now end,
    p_last_donation_date,
    case when p_last_donation_date is not null
              and p_last_donation_date + private.setting_int('contact_pause_days') > (v_now at time zone 'Asia/Dhaka')::date
         then (p_last_donation_date + private.setting_int('contact_pause_days'))::timestamp at time zone 'Asia/Dhaka' end,
    case when p_last_donation_date is not null
              and p_last_donation_date + private.setting_int('contact_pause_days') > (v_now at time zone 'Asia/Dhaka')::date
         then 'donated' end,
    coalesce(p_is_fictional, false), p_source, v_now, v_now
  ) returning id into v_id;

  insert into private.donor_contacts (donor_id, phone_e164, email, updated_at)
  values (v_id, v_phone, nullif(lower(btrim(coalesce(p_email, ''))), ''), v_now);
  insert into private.donor_areas (donor_id, area_id)
  select v_id, a from unnest(coalesce(p_area_ids, '{}')) a
  on conflict do nothing;
  return v_id;
end;
$$;

create function private.withdraw_donor(p_donor uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  insert into private.suppressed_phones (phone_hash)
  select private.phone_hash(phone_e164) from private.donor_contacts where donor_id = p_donor
  on conflict do nothing;
  delete from private.donor_holds where donor_id = p_donor;
  delete from private.donor_areas where donor_id = p_donor;
  delete from private.donor_contacts where donor_id = p_donor;
  delete from private.donor_access_tokens where donor_id = p_donor;
  update private.donors
  set status = 'withdrawn', consent_direct_share = false, consent_at = null, first_name = '-',
      last_donation_date = null, self_paused_until = null, updated_at = private.now()
  where id = p_donor;
  update private.review_items set status = 'resolved', resolved_at = private.now(), resolution = 'donor_withdrew'
  where donor_id = p_donor and status = 'open' and kind <> 'abuse_report';
end;
$$;

create function private.resolve_donor_reviews(p_donor uuid, p_kinds text[], p_resolution text)
returns void language sql security definer set search_path = '' as $$
  update private.review_items
  set status = 'resolved', resolved_at = private.now(), resolution = p_resolution
  where donor_id = p_donor and status = 'open' and kind = any (p_kinds)
$$;

-- ---------------------------------------------------------------------------
-- Donor portal RPCs (callable from the personal link without signing in)
-- ---------------------------------------------------------------------------
create function public.donor_portal(p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid := private.donor_from_token(p_token);
  d private.donors;
  v_phone text;
begin
  select * into d from private.donors where id = v_donor;
  select phone_e164 into v_phone from private.donor_contacts where donor_id = v_donor;
  return jsonb_build_object(
    'first_name', d.first_name,
    'blood_group', d.blood_group,
    'status', d.status,
    'consent_direct_share', d.consent_direct_share,
    'phone_masked', case when v_phone is null then null else substr(v_phone, 4, 3) || '*****' || right(v_phone, 3) end,
    'areas', (select coalesce(jsonb_agg(da.area_id order by da.area_id), '[]'::jsonb) from private.donor_areas da where da.donor_id = v_donor),
    'last_donation_date', d.last_donation_date,
    'paused_until', d.self_paused_until,
    'unavailable_until', d.unavailable_until,
    'shared_last_30_days', (select count(distinct x.requester_id) from private.contact_reveals x
                            where x.donor_id = v_donor and x.revealed_at > private.now() - interval '30 days'),
    'questions', (select coalesce(jsonb_agg(distinct i.kind), '[]'::jsonb) from private.review_items i
                  where i.donor_id = v_donor and i.status = 'open' and i.kind <> 'abuse_report')
  );
end;
$$;

create function public.donor_portal_update(
  p_token text, p_first_name text, p_phone text, p_area_ids text[], p_last_donation_date date
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid := private.donor_from_token(p_token);
  v_phone text := private.normalize_bd_phone(p_phone);
  v_now timestamptz := private.now();
  v_today date := (private.now() at time zone 'Asia/Dhaka')::date;
  v_pause_end date;
begin
  if v_phone is null then
    raise exception 'INVALID_PHONE' using errcode = '22023';
  end if;
  if exists (select 1 from private.donor_contacts where phone_e164 = v_phone and donor_id <> v_donor) then
    raise exception 'DUPLICATE_PHONE' using errcode = '23505';
  end if;
  if p_last_donation_date is not null and p_last_donation_date > v_today then
    raise exception 'INVALID_DATE' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(coalesce(p_area_ids, '{}')) a where not exists (select 1 from public.areas where id = a and is_active)) then
    raise exception 'INVALID_AREA' using errcode = '22023';
  end if;

  update private.donors set first_name = btrim(p_first_name), last_donation_date = p_last_donation_date, updated_at = v_now
  where id = v_donor;
  update private.donor_contacts set phone_e164 = v_phone, phone_status = 'ok', updated_at = v_now where donor_id = v_donor;
  delete from private.donor_areas where donor_id = v_donor and area_id <> all (coalesce(p_area_ids, '{}'));
  insert into private.donor_areas (donor_id, area_id) select v_donor, a from unnest(coalesce(p_area_ids, '{}')) a
  on conflict do nothing;

  -- The donor's own date replaces a reported one.
  v_pause_end := p_last_donation_date + private.setting_int('contact_pause_days');
  update private.donors
  set unavailable_until = case when v_pause_end is not null and v_pause_end > v_today
                               then v_pause_end::timestamp at time zone 'Asia/Dhaka' end,
      unavailable_reason = case when v_pause_end is not null and v_pause_end > v_today then 'donated' end
  where id = v_donor and (unavailable_reason in ('reported_recent_donation', 'donated') or unavailable_reason is null);

  if coalesce(array_length(p_area_ids, 1), 0) = 0 then
    update private.donors set status = 'pending_consent', consent_direct_share = false, consent_at = null
    where id = v_donor and status = 'active';
  end if;

  perform private.resolve_donor_reviews(v_donor,
    array['wrong_number', 'recent_donation_confirm', 'area_review', 'still_there_check'], 'donor_updated');
  update private.donors set low_priority_until = null where id = v_donor;
  perform private.audit('DONOR_SELF_UPDATED', null, v_donor, '{}'::jsonb);
  return public.donor_portal(p_token);
end;
$$;

create function public.donor_portal_set_consent(p_token text, p_consent boolean)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid := private.donor_from_token(p_token);
begin
  if p_consent then
    if not exists (select 1 from private.donor_areas where donor_id = v_donor) then
      raise exception 'AREAS_REQUIRED' using errcode = '22023';
    end if;
    update private.donors
    set status = 'active', consent_direct_share = true, consent_at = private.now(), review_reason = null, updated_at = private.now()
    where id = v_donor and status <> 'withdrawn';
    perform private.resolve_donor_reviews(v_donor, array['do_not_call'], 'donor_reconsented');
  else
    update private.donors
    set status = 'pending_consent', consent_direct_share = false, consent_at = null, updated_at = private.now()
    where id = v_donor and status <> 'withdrawn';
    delete from private.donor_holds where donor_id = v_donor;
  end if;
  perform private.audit('DONOR_CONSENT_CHANGED', null, v_donor, jsonb_build_object('consent', p_consent));
  return public.donor_portal(p_token);
end;
$$;

-- p_days: null = until I resume, 0 = resume now.
create function public.donor_portal_pause(p_token text, p_days integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid := private.donor_from_token(p_token);
begin
  if p_days is not null and (p_days < 0 or p_days > 365) then
    raise exception 'INVALID_DAYS' using errcode = '22023';
  end if;
  update private.donors
  set self_paused_until = case when p_days is null then 'infinity'::timestamptz
                               when p_days = 0 then null
                               else private.now() + make_interval(days => p_days) end,
      updated_at = private.now()
  where id = v_donor;
  if p_days is distinct from 0 then
    delete from private.donor_holds where donor_id = v_donor and kind <> 'agreed';
  end if;
  perform private.audit('DONOR_PAUSE_CHANGED', null, v_donor, jsonb_build_object('days', p_days));
  return public.donor_portal(p_token);
end;
$$;

create function public.donor_portal_withdraw(p_token text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid := private.donor_from_token(p_token);
begin
  perform private.withdraw_donor(v_donor);
  perform private.audit('DONOR_WITHDREW', null, v_donor, '{}'::jsonb);
  return jsonb_build_object('withdrawn', true);
end;
$$;

create function public.donor_portal_report_misuse(p_token text, p_note text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_donor uuid := private.donor_from_token(p_token);
begin
  insert into private.review_items (donor_id, kind, note, created_at)
  values (v_donor, 'abuse_report', nullif(left(private.strip_long_numbers(btrim(coalesce(p_note, ''))), 500), ''), private.now());
  perform private.audit('DONOR_REPORTED_MISUSE', null, v_donor, '{}'::jsonb);
  return jsonb_build_object('received', true);
end;
$$;

revoke all on all tables in schema private from public, anon, authenticated;
revoke all on all functions in schema private from public, anon, authenticated;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.donor_portal(text)',
    'public.donor_portal_update(text, text, text, text[], date)',
    'public.donor_portal_set_consent(text, boolean)',
    'public.donor_portal_pause(text, integer)',
    'public.donor_portal_withdraw(text)',
    'public.donor_portal_report_misuse(text, text)'
  ] loop
    execute format('revoke execute on function %s from public', f);
    execute format('grant execute on function %s to anon, authenticated', f);
  end loop;
end;
$$;
