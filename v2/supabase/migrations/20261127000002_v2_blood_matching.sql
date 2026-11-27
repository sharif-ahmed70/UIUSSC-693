-- UIUSSC v2 / 002 blood matching
-- Requester-driven donor contact: cards without numbers, one number at a time through
-- reveal_donor_contact(), holds, quotas, call outcomes kept separate from donor state,
-- help requests and coordinator tools. Every table is private; access is RPC-only.

-- ---------------------------------------------------------------------------
-- Donors
-- ---------------------------------------------------------------------------
create table private.donors (
  id uuid primary key default gen_random_uuid(),
  first_name text not null check (char_length(btrim(first_name)) between 1 and 40),
  blood_group text not null check (blood_group in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
  status text not null default 'pending_consent'
    check (status in ('pending_consent', 'active', 'needs_review', 'withdrawn')),
  consent_direct_share boolean not null default false,
  consent_at timestamptz,
  self_paused_until timestamptz,
  unavailable_until timestamptz,
  unavailable_reason text check (unavailable_reason in ('not_today', 'reported_recent_donation', 'donated', 'coordinator')),
  review_reason text,
  last_donation_date date,
  last_shared_at timestamptz,
  rest_until timestamptz,
  low_priority_until timestamptz,
  is_fictional boolean not null default false,
  source text not null default 'import' check (source in ('import', 'self_registration', 'coordinator', 'fictional_seed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint donors_active_requires_consent check (status <> 'active' or (consent_direct_share and consent_at is not null))
);
create index donors_match_idx on private.donors (blood_group, status) where status = 'active';

create table private.donor_contacts (
  donor_id uuid primary key references private.donors (id) on delete cascade,
  phone_e164 text not null unique check (phone_e164 ~ '^\+8801[0-9]{9}$'),
  email text,
  phone_status text not null default 'ok' check (phone_status in ('ok', 'reported_wrong')),
  updated_at timestamptz not null default now()
);

create table private.donor_areas (
  donor_id uuid not null references private.donors (id) on delete cascade,
  area_id text not null references public.areas (id),
  primary key (donor_id, area_id)
);
create index donor_areas_area_idx on private.donor_areas (area_id);

-- Hashes of withdrawn numbers so a later import cannot silently re-add them.
create table private.suppressed_phones (
  phone_hash text primary key,
  created_at timestamptz not null default now()
);

insert into private.settings (key, value, description)
values ('suppression_pepper', to_jsonb(replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')),
        'Secret mixed into suppressed phone hashes');

create function private.phone_hash(p_phone_e164 text)
returns text language sql stable set search_path = '' as $$
  select encode(sha256(convert_to(
    (select value #>> '{}' from private.settings where key = 'suppression_pepper') || ':' || p_phone_e164, 'UTF8')), 'hex')
$$;

-- ---------------------------------------------------------------------------
-- Requests, cards, reveals, holds
-- ---------------------------------------------------------------------------
create table private.blood_requests (
  id uuid primary key default gen_random_uuid(),
  ref text not null unique,
  requester_id uuid not null references auth.users (id) on delete restrict,
  blood_group text not null check (blood_group in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-')),
  component text not null check (component in ('whole_blood', 'packed_red_cells', 'platelets', 'plasma')),
  units_needed smallint not null check (units_needed between 1 and 10),
  hospital_id uuid not null references public.hospitals (id),
  area_id text not null references public.areas (id),
  needed_at timestamptz not null,
  status text not null default 'open' check (status in ('open', 'fulfilled', 'closed_elsewhere', 'cancelled', 'expired')),
  bonus_reveals smallint not null default 0 check (bonus_reveals between 0 and 20),
  help_requested_at timestamptz,
  help_note text check (char_length(help_note) <= 500),
  last_activity_at timestamptz not null,
  created_at timestamptz not null,
  closed_at timestamptz,
  close_reason text
);
-- R5: one open request per student, enforced by the database itself.
create unique index blood_requests_one_open_idx on private.blood_requests (requester_id) where status = 'open';
create index blood_requests_open_needed_idx on private.blood_requests (needed_at) where status = 'open';

create table private.request_areas (
  request_id uuid not null references private.blood_requests (id) on delete cascade,
  area_id text not null references public.areas (id),
  added_by text not null check (added_by in ('hospital', 'nearby', 'coordinator')),
  primary key (request_id, area_id)
);

create table private.request_cards (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references private.blood_requests (id) on delete cascade,
  donor_id uuid not null references private.donors (id) on delete cascade,
  position smallint not null,
  created_at timestamptz not null,
  retired_at timestamptz,
  retired_reason text check (retired_reason in ('ineligible', 'request_closed')),
  unique (request_id, donor_id),
  unique (request_id, position)
);
create index request_cards_donor_idx on private.request_cards (donor_id) where retired_at is null;

create table private.contact_reveals (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references private.blood_requests (id) on delete cascade,
  card_id uuid not null references private.request_cards (id) on delete cascade,
  donor_id uuid not null references private.donors (id) on delete cascade,
  requester_id uuid not null references auth.users (id) on delete cascade,
  counts_toward_quota boolean not null,
  revealed_at timestamptz not null,
  last_opened_at timestamptz not null,
  outcome text check (outcome in ('no_answer', 'call_back', 'not_today', 'wrong_area', 'recently_donated',
                                  'wrong_number', 'do_not_call', 'agreed', 'donated')),
  outcome_at timestamptz,
  callback_at timestamptz,
  unique (request_id, donor_id)
);
create index contact_reveals_requester_idx on private.contact_reveals (requester_id, revealed_at desc);
create index contact_reveals_donor_idx on private.contact_reveals (donor_id, revealed_at desc);

create table private.contact_outcome_log (
  id bigint generated always as identity primary key,
  reveal_id uuid not null references private.contact_reveals (id) on delete cascade,
  outcome text not null,
  reported_at timestamptz not null
);

-- One row per donor: the primary key makes holds exclusive.
create table private.donor_holds (
  donor_id uuid primary key references private.donors (id) on delete cascade,
  request_id uuid not null references private.blood_requests (id) on delete cascade,
  requester_id uuid not null,
  kind text not null check (kind in ('call', 'callback', 'agreed')),
  expires_at timestamptz not null
);

create table private.review_items (
  id uuid primary key default gen_random_uuid(),
  donor_id uuid references private.donors (id) on delete cascade,
  request_id uuid references private.blood_requests (id) on delete set null,
  subject_user_id uuid references auth.users (id) on delete cascade,
  kind text not null check (kind in ('wrong_number', 'do_not_call', 'recent_donation_confirm', 'area_review',
                                     'still_there_check', 'abuse_report')),
  note text check (char_length(note) <= 500),
  status text not null default 'open' check (status in ('open', 'resolved')),
  created_at timestamptz not null,
  resolved_at timestamptz,
  resolved_by uuid references auth.users (id) on delete set null,
  resolution text
);
create unique index review_items_open_donor_kind_idx on private.review_items (donor_id, kind)
  where status = 'open' and kind <> 'abuse_report';

-- ---------------------------------------------------------------------------
-- Internal helpers
-- ---------------------------------------------------------------------------
create function private.strip_long_numbers(p text)
returns text language sql immutable set search_path = '' as $$
  select regexp_replace(coalesce(p, ''), '[0-9][0-9 +()-]{8,}[0-9]', '[number removed]', 'g')
$$;

create function private.add_review(p_kind text, p_donor uuid, p_request uuid, p_note text default null)
returns void language sql security definer set search_path = '' as $$
  insert into private.review_items (donor_id, request_id, kind, note, created_at)
  values (p_donor, p_request, p_kind, nullif(private.strip_long_numbers(p_note), ''), private.now())
  on conflict (donor_id, kind) where status = 'open' and kind <> 'abuse_report' do nothing
$$;

create function private.expire_stale_requests()
returns void language plpgsql security definer set search_path = '' as $$
declare
  v_now timestamptz := private.now();
begin
  with expired as (
    update private.blood_requests r
    set status = 'expired', closed_at = v_now, close_reason = 'expired'
    where r.status = 'open'
      and r.needed_at + make_interval(hours => private.setting_int('request_expire_hours_after_needed')) < v_now
    returning r.id
  )
  delete from private.donor_holds h using expired e where h.request_id = e.id;
end;
$$;

create function private.held_by_other(p_donor uuid, p_request uuid, p_now timestamptz)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.donor_holds h
    where h.donor_id = p_donor and h.request_id <> p_request and h.expires_at > p_now
  )
$$;

-- Non-medical eligibility for one request. Medical eligibility stays with the hospital.
create function private.donor_eligible(
  p_donor uuid, p_request uuid, p_requester uuid, p_now timestamptz, p_ignore_rest boolean
) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from private.donors d
    join private.donor_contacts c on c.donor_id = d.id and c.phone_status = 'ok'
    join private.blood_requests r on r.id = p_request
    where d.id = p_donor
      and d.status = 'active'
      and d.consent_direct_share
      and d.is_fictional = private.setting_bool('use_fictional_donors')
      and d.blood_group = r.blood_group
      and (d.self_paused_until is null or d.self_paused_until <= p_now)
      and (d.unavailable_until is null or d.unavailable_until <= p_now)
      and (p_ignore_rest or d.rest_until is null or d.rest_until <= p_now)
      and exists (
        select 1 from private.donor_areas da
        join private.request_areas ra on ra.area_id = da.area_id and ra.request_id = r.id
        where da.donor_id = d.id
      )
      and not exists (
        select 1 from private.contact_reveals x
        where x.request_id = r.id and x.donor_id = d.id
          and x.outcome in ('not_today', 'wrong_area', 'recently_donated', 'wrong_number', 'do_not_call', 'donated')
      )
      and (
        select count(distinct x.requester_id) from private.contact_reveals x
        where x.donor_id = d.id and x.revealed_at > p_now - interval '7 days' and x.requester_id <> p_requester
      ) < private.setting_int('donor_week_requester_cap')
  )
$$;

create function private.units_still_needed(p_request uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select r.units_needed - (
    select count(*) from private.contact_reveals x
    where x.request_id = r.id and x.outcome in ('agreed', 'donated')
  )::integer
  from private.blood_requests r where r.id = p_request
$$;

create function private.quota_for(p_request uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  with r as (select * from private.blood_requests where id = p_request),
  lim as (
    select
      least(private.setting_int('daily_reveal_ceiling'),
            private.setting_int('daily_reveal_cap') + private.setting_int('daily_reveal_per_extra_unit') * (r.units_needed - 1))
        + r.bonus_reveals as daily_limit,
      private.setting_int('monthly_reveal_cap') + r.bonus_reveals as monthly_limit,
      r.requester_id
    from r
  )
  select jsonb_build_object(
    'daily_limit', lim.daily_limit,
    'daily_used', (select count(distinct x.donor_id) from private.contact_reveals x
                   where x.requester_id = lim.requester_id and x.counts_toward_quota
                     and x.revealed_at > private.now() - interval '24 hours'),
    'monthly_limit', lim.monthly_limit,
    'monthly_used', (select count(distinct x.donor_id) from private.contact_reveals x
                     where x.requester_id = lim.requester_id and x.counts_toward_quota
                       and x.revealed_at > private.now() - interval '30 days')
  )
  from lim
$$;

-- Returns null when a new number may be opened, otherwise the reason it may not.
create function private.next_reveal_block(p_request uuid)
returns text language plpgsql stable security definer set search_path = '' as $$
declare
  v_status text;
  v_needed integer := private.units_still_needed(p_request);
  v_outstanding integer;
  q jsonb := private.quota_for(p_request);
begin
  select status into v_status from private.blood_requests where id = p_request;
  if v_status is distinct from 'open' then
    return 'request_closed';
  end if;
  if v_needed <= 0 then
    return 'not_needed';
  end if;
  select count(*) into v_outstanding from private.contact_reveals where request_id = p_request and outcome is null;
  -- R1: opened-but-unreported numbers may not exceed the units still needed (max 3).
  if v_outstanding >= least(greatest(v_needed, 1), 3) then
    return 'outcome_pending';
  end if;
  if (q ->> 'daily_used')::integer >= (q ->> 'daily_limit')::integer then
    return 'daily_limit';
  end if;
  if (q ->> 'monthly_used')::integer >= (q ->> 'monthly_limit')::integer then
    return 'monthly_limit';
  end if;
  return null;
end;
$$;

-- Keeps the card list useful: 3 cards at first, then one extra at a time (R2).
-- Cards never hold a donor; only an opened number does.
create function private.top_up_cards(p_request uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
  v_now timestamptz := private.now();
  v_reveals integer;
  v_avail integer;
  v_need integer;
  v_pos integer;
  d record;
begin
  select * into r from private.blood_requests where id = p_request;
  if not found or r.status <> 'open' then
    return;
  end if;

  -- Retire unrevealed cards whose donor can no longer be offered (resting donors are kept).
  update private.request_cards c
  set retired_at = v_now, retired_reason = 'ineligible'
  where c.request_id = p_request and c.retired_at is null
    and not exists (select 1 from private.contact_reveals x where x.card_id = c.id)
    and not private.donor_eligible(c.donor_id, p_request, r.requester_id, v_now, true);

  if private.units_still_needed(p_request) <= 0 then
    return;
  end if;

  select count(*) into v_reveals from private.contact_reveals where request_id = p_request;
  select count(*) into v_avail
  from private.request_cards c
  join private.donors dn on dn.id = c.donor_id
  where c.request_id = p_request and c.retired_at is null
    and not exists (select 1 from private.contact_reveals x where x.card_id = c.id)
    and not private.held_by_other(c.donor_id, p_request, v_now)
    and (dn.rest_until is null or dn.rest_until <= v_now);

  v_need := greatest(private.setting_int('initial_cards') - v_reveals, 1) - v_avail;
  if v_need <= 0 then
    return;
  end if;

  select coalesce(max(position), 0) into v_pos from private.request_cards where request_id = p_request;

  for d in
    select dn.id
    from private.donors dn
    where dn.blood_group = r.blood_group
      and dn.status = 'active'
      and not exists (select 1 from private.request_cards c where c.request_id = p_request and c.donor_id = dn.id)
      and not private.held_by_other(dn.id, p_request, v_now)
      and private.donor_eligible(dn.id, p_request, r.requester_id, v_now, false)
    order by
      -- donors not already offered on another open request come first
      exists (
        select 1 from private.request_cards oc
        join private.blood_requests orq on orq.id = oc.request_id
        where oc.donor_id = dn.id and oc.request_id <> p_request and orq.status = 'open'
          and oc.retired_at is null
          and not exists (select 1 from private.contact_reveals ox where ox.card_id = oc.id)
      ),
      coalesce(dn.low_priority_until > v_now, false),
      dn.last_shared_at asc nulls first,
      random()
    limit v_need
  loop
    v_pos := v_pos + 1;
    insert into private.request_cards (request_id, donor_id, position, created_at)
    values (p_request, d.id, v_pos, v_now);
  end loop;
end;
$$;

-- What the requester sees. Never contains a phone number or a donor name.
create function private.request_snapshot(p_request uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  r private.blood_requests;
  v_now timestamptz := private.now();
  v_block text := private.next_reveal_block(p_request);
  v_needed integer := private.units_still_needed(p_request);
  v_cards jsonb;
begin
  select * into r from private.blood_requests where id = p_request;

  select coalesce(jsonb_agg(card order by (card ->> 'position')::integer), '[]'::jsonb) into v_cards
  from (
    select jsonb_build_object(
      'card_id', c.id,
      'position', c.position,
      'blood_group', dn.blood_group,
      'matching_areas', (
        select coalesce(jsonb_agg(a.name_bn order by a.name_bn), '[]'::jsonb)
        from private.donor_areas da
        join private.request_areas ra on ra.area_id = da.area_id and ra.request_id = r.id
        join public.areas a on a.id = da.area_id
        where da.donor_id = dn.id
      ),
      'last_donation_hint', case
        when dn.last_donation_date is null then 'unknown'
        when dn.last_donation_date < (v_now at time zone 'Asia/Dhaka')::date - 120 then 'over_4_months'
        else 'within_4_months' end,
      'shared_hint', case
        when x.id is not null then 'opened_by_you'
        when dn.last_shared_at is null then 'never'
        when dn.last_shared_at < v_now - interval '30 days' then 'over_30_days'
        else 'within_30_days' end,
      'state', case
        when x.id is not null then 'opened'
        when private.held_by_other(dn.id, r.id, v_now) or (dn.rest_until is not null and dn.rest_until > v_now) then 'busy'
        when v_block is not null then 'locked'
        else 'available' end,
      'opened', case when x.id is null then null else jsonb_build_object(
        'reveal_id', x.id,
        'outcome', x.outcome,
        'outcome_at', x.outcome_at,
        'callback_at', x.callback_at,
        'retry_at', case when x.outcome = 'no_answer'
                         then x.outcome_at + make_interval(mins => private.setting_int('no_answer_retry_minutes')) end,
        'hold_expires_at', (select h.expires_at from private.donor_holds h
                            where h.donor_id = dn.id and h.request_id = r.id and h.expires_at > v_now)
      ) end
    ) as card
    from private.request_cards c
    join private.donors dn on dn.id = c.donor_id
    left join private.contact_reveals x on x.card_id = c.id
    where c.request_id = r.id and (c.retired_at is null or x.id is not null)
  ) cards;

  return jsonb_build_object(
    'request', jsonb_build_object(
      'id', r.id, 'ref', r.ref, 'blood_group', r.blood_group, 'component', r.component,
      'units_needed', r.units_needed, 'needed_at', r.needed_at, 'status', r.status,
      'hospital', (select name from public.hospitals where id = r.hospital_id),
      'area_id', r.area_id,
      'areas', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name_bn', a.name_bn, 'added_by', ra.added_by)), '[]'::jsonb)
                from private.request_areas ra join public.areas a on a.id = ra.area_id where ra.request_id = r.id),
      'help_requested_at', r.help_requested_at,
      'close_reason', r.close_reason
    ),
    'progress', jsonb_build_object(
      'agreed', (select count(*) from private.contact_reveals where request_id = r.id and outcome = 'agreed'),
      'donated', (select count(*) from private.contact_reveals where request_id = r.id and outcome = 'donated'),
      'still_needed', greatest(v_needed, 0)
    ),
    'quota', private.quota_for(r.id),
    'next_reveal', jsonb_build_object(
      'allowed', v_block is null and exists (select 1 from jsonb_array_elements(v_cards) e where e ->> 'state' = 'available'),
      'reason', coalesce(v_block, case when not exists (select 1 from jsonb_array_elements(v_cards) e where e ->> 'state' = 'available')
                                       then 'no_available_donor' end)
    ),
    'nearby_areas', (
      select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name_bn', a.name_bn) order by a.name_bn), '[]'::jsonb)
      from public.area_neighbors n join public.areas a on a.id = n.neighbor_id and a.is_active
      where n.area_id = r.area_id
        and not exists (select 1 from private.request_areas ra where ra.request_id = r.id and ra.area_id = n.neighbor_id)
    ),
    'cards', v_cards
  );
end;
$$;

create function private.release_request_holds(p_request uuid, p_reason text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  delete from private.donor_holds where request_id = p_request;
  update private.request_cards
  set retired_at = private.now(), retired_reason = p_reason
  where request_id = p_request and retired_at is null
    and not exists (select 1 from private.contact_reveals x where x.card_id = request_cards.id);
end;
$$;

create function private.require_own_open_request(p_request uuid)
returns private.blood_requests language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
begin
  select * into r from private.blood_requests where id = p_request for update;
  if not found or r.requester_id is distinct from auth.uid() then
    raise exception 'REQUEST_NOT_FOUND' using errcode = '42501';
  end if;
  return r;
end;
$$;

-- ---------------------------------------------------------------------------
-- Requester RPCs
-- ---------------------------------------------------------------------------
create function public.create_blood_request(
  p_blood_group text, p_component text, p_units integer, p_hospital_id uuid, p_needed_at timestamptz
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_now timestamptz;
  v_area text;
  v_id uuid;
  v_ref text;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('blood-requester:' || v_uid::text, 0));
  perform private.expire_stale_requests();
  v_now := private.now();

  if not private.is_verified(v_uid) then
    raise exception 'NOT_VERIFIED' using errcode = '42501';
  end if;
  if exists (select 1 from private.blood_requests where requester_id = v_uid and status = 'open') then
    raise exception 'ONE_OPEN_REQUEST' using errcode = 'P0001',
      hint = 'Close or finish the open request first, or ask a coordinator.';
  end if;
  select area_id into v_area from public.hospitals where id = p_hospital_id and is_active;
  if v_area is null then
    raise exception 'INVALID_HOSPITAL' using errcode = '22023';
  end if;
  if p_needed_at is null or p_needed_at < v_now - interval '1 hour' or p_needed_at > v_now + interval '14 days' then
    raise exception 'INVALID_NEEDED_AT' using errcode = '22023';
  end if;

  v_ref := 'BR-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
  insert into private.blood_requests
    (ref, requester_id, blood_group, component, units_needed, hospital_id, area_id, needed_at, last_activity_at, created_at)
  values (v_ref, v_uid, p_blood_group, p_component, p_units, p_hospital_id, v_area, p_needed_at, v_now, v_now)
  returning id into v_id;
  insert into private.request_areas (request_id, area_id, added_by) values (v_id, v_area, 'hospital');

  perform private.audit('REQUEST_CREATED', v_id, null,
    jsonb_build_object('blood_group', p_blood_group, 'component', p_component, 'units', p_units));
  perform private.top_up_cards(v_id);
  return private.request_snapshot(v_id);
end;
$$;

create function public.get_my_request(p_request_id uuid default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid := p_request_id;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  perform private.expire_stale_requests();
  if v_id is null then
    select id into v_id from private.blood_requests where requester_id = v_uid order by created_at desc limit 1;
    if v_id is null then
      return null;
    end if;
  end if;
  perform private.require_own_open_request(v_id);
  perform private.top_up_cards(v_id);
  return private.request_snapshot(v_id);
end;
$$;

-- The only way a requester receives a donor's number. Returns exactly one number.
create function public.reveal_donor_contact(p_request_id uuid, p_card_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_now timestamptz;
  r private.blood_requests;
  c private.request_cards;
  x private.contact_reveals;
  v_block text;
  v_known boolean;
  v_retry boolean := false;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  -- Serialises this student's own taps, tabs and refreshes so quotas cannot be raced.
  perform pg_advisory_xact_lock(hashtextextended('blood-requester:' || v_uid::text, 0));
  perform private.expire_stale_requests();
  v_now := private.now();

  if not private.is_verified(v_uid) then
    raise exception 'NOT_VERIFIED' using errcode = '42501';
  end if;
  r := private.require_own_open_request(p_request_id);
  if r.status <> 'open' then
    return jsonb_build_object('status', 'request_closed');
  end if;
  select * into c from private.request_cards where id = p_card_id and request_id = p_request_id;
  if not found then
    raise exception 'CARD_NOT_FOUND' using errcode = '42501';
  end if;

  -- Serialises holds on this donor across all requesters.
  perform 1 from private.donors where id = c.donor_id for update;

  select * into x from private.contact_reveals where request_id = p_request_id and donor_id = c.donor_id;
  if found then
    v_retry := true;
    if x.outcome in ('not_today', 'wrong_area', 'recently_donated', 'wrong_number', 'do_not_call', 'donated') then
      return jsonb_build_object('status', 'unavailable');
    end if;
    if x.outcome = 'no_answer'
       and v_now < x.outcome_at + make_interval(mins => private.setting_int('no_answer_retry_minutes')) then
      return jsonb_build_object('status', 'retry_later',
        'retry_at', x.outcome_at + make_interval(mins => private.setting_int('no_answer_retry_minutes')));
    end if;
    if not private.donor_eligible(c.donor_id, p_request_id, v_uid, v_now, true) then
      return jsonb_build_object('status', 'unavailable');
    end if;
    if private.held_by_other(c.donor_id, p_request_id, v_now) then
      return jsonb_build_object('status', 'busy');
    end if;
  else
    if c.retired_at is not null then
      return jsonb_build_object('status', 'unavailable');
    end if;
    v_block := private.next_reveal_block(p_request_id);
    v_known := exists (select 1 from private.contact_reveals k where k.requester_id = v_uid and k.donor_id = c.donor_id);
    if v_block is not null and not (v_known and v_block in ('daily_limit', 'monthly_limit')) then
      return jsonb_build_object('status', v_block);
    end if;
    if not private.donor_eligible(c.donor_id, p_request_id, v_uid, v_now, false) then
      if private.donor_eligible(c.donor_id, p_request_id, v_uid, v_now, true) then
        return jsonb_build_object('status', 'busy');   -- resting after a recent no-answer
      end if;
      perform private.top_up_cards(p_request_id);
      return jsonb_build_object('status', 'unavailable');
    end if;
    if private.held_by_other(c.donor_id, p_request_id, v_now) then
      perform private.top_up_cards(p_request_id);
      return jsonb_build_object('status', 'busy');
    end if;
  end if;

  insert into private.donor_holds as h (donor_id, request_id, requester_id, kind, expires_at)
  values (c.donor_id, p_request_id, v_uid, 'call', v_now + make_interval(mins => private.setting_int('hold_minutes')))
  on conflict (donor_id) do update set
    kind = case when h.request_id = excluded.request_id and h.expires_at > v_now and h.kind in ('agreed', 'callback')
                then h.kind else 'call' end,
    expires_at = case when h.request_id = excluded.request_id and h.expires_at > v_now
                      then greatest(h.expires_at, excluded.expires_at) else excluded.expires_at end,
    request_id = excluded.request_id,
    requester_id = excluded.requester_id;

  if v_retry then
    update private.contact_reveals set last_opened_at = v_now where id = x.id returning * into x;
  else
    insert into private.contact_reveals
      (request_id, card_id, donor_id, requester_id, counts_toward_quota, revealed_at, last_opened_at)
    values (p_request_id, c.id, c.donor_id, v_uid, not v_known, v_now, v_now)
    returning * into x;
    update private.donors set last_shared_at = v_now, updated_at = v_now where id = c.donor_id;
  end if;
  update private.blood_requests set last_activity_at = v_now where id = p_request_id;

  perform private.audit('CONTACT_REVEALED', p_request_id, c.donor_id,
    jsonb_build_object('retry', v_retry, 'counted', x.counts_toward_quota and not v_retry));

  return jsonb_build_object(
    'status', 'ok',
    'reveal_id', x.id,
    'counted', x.counts_toward_quota and not v_retry,
    'first_name', (select first_name from private.donors where id = c.donor_id),
    'phone', (select phone_e164 from private.donor_contacts where donor_id = c.donor_id),
    'hold_expires_at', (select expires_at from private.donor_holds where donor_id = c.donor_id)
  );
end;
$$;

create function public.report_contact_outcome(p_reveal_id uuid, p_outcome text, p_callback_minutes integer default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_now timestamptz;
  x private.contact_reveals;
  r private.blood_requests;
  v_minutes integer;
  v_until timestamptz;
  v_pause timestamptz;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('blood-requester:' || v_uid::text, 0));
  perform private.expire_stale_requests();
  v_now := private.now();

  select * into x from private.contact_reveals where id = p_reveal_id for update;
  if not found or x.requester_id <> v_uid then
    raise exception 'REVEAL_NOT_FOUND' using errcode = '42501';
  end if;
  r := private.require_own_open_request(x.request_id);
  if r.status <> 'open' then
    raise exception 'REQUEST_CLOSED' using errcode = 'P0001';
  end if;
  if p_outcome is null or p_outcome not in ('no_answer', 'call_back', 'not_today', 'wrong_area', 'recently_donated',
                                            'wrong_number', 'do_not_call', 'agreed', 'donated') then
    raise exception 'INVALID_OUTCOME' using errcode = '22023';
  end if;
  if x.outcome in ('not_today', 'wrong_area', 'recently_donated', 'wrong_number', 'do_not_call', 'donated') then
    raise exception 'OUTCOME_FINAL' using errcode = 'P0001';
  end if;
  if p_outcome = 'no_answer'
     and v_now < x.last_opened_at + make_interval(secs => private.setting_int('no_answer_min_seconds')) then
    raise exception 'TOO_SOON' using errcode = 'P0001',
      hint = 'Call first; "no answer" is accepted one minute after opening the number.';
  end if;

  perform 1 from private.donors where id = x.donor_id for update;

  update private.contact_reveals
  set outcome = p_outcome, outcome_at = v_now, callback_at = null
  where id = x.id;
  insert into private.contact_outcome_log (reveal_id, outcome, reported_at) values (x.id, p_outcome, v_now);

  if p_outcome in ('no_answer', 'not_today', 'wrong_area', 'recently_donated', 'wrong_number', 'do_not_call', 'donated') then
    delete from private.donor_holds where donor_id = x.donor_id and request_id = x.request_id;
  end if;
  v_pause := v_now + make_interval(days => private.setting_int('contact_pause_days'));

  case p_outcome
    when 'no_answer' then
      update private.donors
      set rest_until = greatest(coalesce(rest_until, v_now), v_now + make_interval(mins => private.setting_int('no_answer_rest_minutes'))),
          updated_at = v_now
      where id = x.donor_id;
      if (select count(distinct cr.request_id) from private.contact_reveals cr
          where cr.donor_id = x.donor_id and cr.outcome = 'no_answer' and cr.outcome_at > v_now - interval '14 days')
         >= private.setting_int('low_priority_no_answer_requests') then
        update private.donors set low_priority_until = v_now + interval '14 days'
        where id = x.donor_id and (low_priority_until is null or low_priority_until < v_now);
        perform private.add_review('still_there_check', x.donor_id, x.request_id);
      end if;

    when 'call_back' then
      v_minutes := least(greatest(coalesce(p_callback_minutes, 30), 5), private.setting_int('callback_max_minutes'));
      v_until := v_now + make_interval(mins => v_minutes);
      update private.contact_reveals set callback_at = v_until where id = x.id;
      if not private.held_by_other(x.donor_id, x.request_id, v_now) then
        insert into private.donor_holds as h (donor_id, request_id, requester_id, kind, expires_at)
        values (x.donor_id, x.request_id, v_uid, 'callback', v_until)
        on conflict (donor_id) do update set request_id = excluded.request_id, requester_id = excluded.requester_id,
          kind = 'callback', expires_at = excluded.expires_at;
      end if;

    when 'not_today' then
      v_until := v_now + make_interval(hours => private.setting_int('not_today_hours'));
      update private.donors set unavailable_until = v_until, unavailable_reason = 'not_today', updated_at = v_now
      where id = x.donor_id and (unavailable_until is null or unavailable_until < v_until);

    when 'wrong_area' then
      if (select count(*) from private.contact_reveals cr
          join private.blood_requests br on br.id = cr.request_id
          where cr.donor_id = x.donor_id and cr.outcome = 'wrong_area' and br.area_id = r.area_id
            and cr.outcome_at > v_now - interval '60 days') >= 2 then
        perform private.add_review('area_review', x.donor_id, x.request_id);
      end if;

    when 'recently_donated' then
      update private.donors set unavailable_until = v_pause, unavailable_reason = 'reported_recent_donation', updated_at = v_now
      where id = x.donor_id and (unavailable_until is null or unavailable_until < v_pause);
      perform private.add_review('recent_donation_confirm', x.donor_id, x.request_id);

    when 'wrong_number' then
      update private.donor_contacts set phone_status = 'reported_wrong', updated_at = v_now where donor_id = x.donor_id;
      perform private.add_review('wrong_number', x.donor_id, x.request_id);

    when 'do_not_call' then
      update private.donors set status = 'needs_review', review_reason = 'do_not_call_reported', updated_at = v_now
      where id = x.donor_id;
      perform private.add_review('do_not_call', x.donor_id, x.request_id);

    when 'agreed' then
      v_until := greatest(v_now + make_interval(mins => private.setting_int('hold_minutes')),
                          least(r.needed_at + make_interval(hours => private.setting_int('agreed_hold_hours_after_needed')),
                                v_now + make_interval(hours => private.setting_int('agreed_hold_max_hours'))));
      if not private.held_by_other(x.donor_id, x.request_id, v_now) then
        insert into private.donor_holds as h (donor_id, request_id, requester_id, kind, expires_at)
        values (x.donor_id, x.request_id, v_uid, 'agreed', v_until)
        on conflict (donor_id) do update set request_id = excluded.request_id, requester_id = excluded.requester_id,
          kind = 'agreed', expires_at = excluded.expires_at;
      end if;

    when 'donated' then
      update private.donors
      set unavailable_until = greatest(coalesce(unavailable_until, v_pause), v_pause),
          unavailable_reason = 'donated',
          last_donation_date = (v_now at time zone 'Asia/Dhaka')::date,
          updated_at = v_now
      where id = x.donor_id;
      if (select count(*) from private.contact_reveals where request_id = x.request_id and outcome = 'donated') >= r.units_needed then
        update private.blood_requests set status = 'fulfilled', closed_at = v_now, close_reason = 'fulfilled'
        where id = x.request_id;
        perform private.release_request_holds(x.request_id, 'request_closed');
      end if;
  end case;

  update private.blood_requests set last_activity_at = v_now where id = x.request_id;
  perform private.audit('CONTACT_OUTCOME', x.request_id, x.donor_id, jsonb_build_object('outcome', p_outcome));
  perform private.top_up_cards(x.request_id);
  return private.request_snapshot(x.request_id);
end;
$$;

create function public.close_blood_request(p_request_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  if p_reason not in ('arranged_elsewhere', 'no_longer_needed') then
    raise exception 'INVALID_REASON' using errcode = '22023';
  end if;
  select * into r from private.blood_requests where id = p_request_id for update;
  if not found or (r.requester_id <> auth.uid() and not private.has_role('blood_coordinator')) then
    raise exception 'REQUEST_NOT_FOUND' using errcode = '42501';
  end if;
  if r.status = 'open' then
    update private.blood_requests
    set status = case when p_reason = 'arranged_elsewhere' then 'closed_elsewhere' else 'cancelled' end,
        closed_at = private.now(), close_reason = p_reason, last_activity_at = private.now()
    where id = r.id;
    perform private.release_request_holds(r.id, 'request_closed');
    perform private.audit('REQUEST_CLOSED', r.id, null, jsonb_build_object('reason', p_reason));
  end if;
  return private.request_snapshot(r.id);
end;
$$;

-- Always available, from the first screen. No "use five numbers first" rule.
create function public.request_help(p_request_id uuid, p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  r := private.require_own_open_request(p_request_id);
  if r.status <> 'open' then
    raise exception 'REQUEST_CLOSED' using errcode = 'P0001';
  end if;
  update private.blood_requests
  set help_requested_at = private.now(),
      help_note = nullif(left(private.strip_long_numbers(btrim(coalesce(p_note, ''))), 500), ''),
      last_activity_at = private.now()
  where id = r.id;
  perform private.audit('HELP_REQUESTED', r.id, null, '{}'::jsonb);
  return private.request_snapshot(r.id);
end;
$$;

create function public.add_nearby_area(p_request_id uuid, p_area_id text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  r := private.require_own_open_request(p_request_id);
  if r.status <> 'open' then
    raise exception 'REQUEST_CLOSED' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.area_neighbors where area_id = r.area_id and neighbor_id = p_area_id) then
    raise exception 'NOT_A_NEARBY_AREA' using errcode = '22023';
  end if;
  insert into private.request_areas (request_id, area_id, added_by) values (r.id, p_area_id, 'nearby')
  on conflict do nothing;
  update private.blood_requests set last_activity_at = private.now() where id = r.id;
  perform private.audit('NEARBY_AREA_ADDED', r.id, null, jsonb_build_object('area_id', p_area_id));
  perform private.top_up_cards(r.id);
  return private.request_snapshot(r.id);
end;
$$;

-- ---------------------------------------------------------------------------
-- Coordinator RPCs
-- ---------------------------------------------------------------------------
create function private.require_coordinator()
returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.has_role('blood_coordinator') then
    raise exception 'NOT_AUTHORIZED' using errcode = '42501';
  end if;
end;
$$;

create function public.coord_open_requests()
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_coordinator();
  perform private.expire_stale_requests();
  return (
    select coalesce(jsonb_agg(row_data order by (row_data ->> 'help_requested_at') is null, row_data ->> 'needed_at'), '[]'::jsonb)
    from (
      select jsonb_build_object(
        'id', r.id, 'ref', r.ref, 'blood_group', r.blood_group, 'component', r.component,
        'units_needed', r.units_needed, 'needed_at', r.needed_at,
        'hospital', h.name, 'area_bn', a.name_bn,
        'help_requested_at', r.help_requested_at, 'help_note', r.help_note,
        'last_activity_at', r.last_activity_at,
        'stalled', r.last_activity_at < private.now() - interval '2 hours',
        'opened_numbers', (select count(*) from private.contact_reveals where request_id = r.id),
        'still_needed', greatest(private.units_still_needed(r.id), 0),
        'requester_name', v.full_name
      ) as row_data
      from private.blood_requests r
      join public.hospitals h on h.id = r.hospital_id
      join public.areas a on a.id = r.area_id
      left join private.student_verifications v on v.user_id = r.requester_id
      where r.status = 'open'
    ) s
  );
end;
$$;

-- Full history so a coordinator can pick up where the student left off.
-- Shows the requester's phone (they consented when verifying), never donor phones.
create function public.coord_request_timeline(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
begin
  perform private.require_coordinator();
  select * into r from private.blood_requests where id = p_request_id;
  if not found then
    raise exception 'REQUEST_NOT_FOUND' using errcode = 'P0002';
  end if;
  perform private.audit('COORD_VIEWED_REQUEST', r.id, null, '{}'::jsonb);
  return jsonb_build_object(
    'request', private.request_snapshot(r.id) -> 'request',
    'progress', private.request_snapshot(r.id) -> 'progress',
    'help_note', r.help_note,
    'requester', (select jsonb_build_object('full_name', v.full_name, 'student_id', v.student_id,
                                            'phone', v.phone_e164, 'method', v.method)
                  from private.student_verifications v where v.user_id = r.requester_id),
    'contacts', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'card_position', c.position, 'donor_id', x.donor_id, 'opened_at', x.revealed_at,
        'outcome', x.outcome, 'outcome_at', x.outcome_at, 'callback_at', x.callback_at,
        'history', (select coalesce(jsonb_agg(jsonb_build_object('outcome', l.outcome, 'at', l.reported_at) order by l.reported_at), '[]'::jsonb)
                    from private.contact_outcome_log l where l.reveal_id = x.id)
      ) order by x.revealed_at), '[]'::jsonb)
      from private.contact_reveals x join private.request_cards c on c.id = x.card_id
      where x.request_id = r.id
    ),
    'events', (
      select coalesce(jsonb_agg(jsonb_build_object('action', e.action, 'at', e.created_at, 'detail', e.detail) order by e.id), '[]'::jsonb)
      from private.audit_events e where e.request_id = r.id and e.action <> 'COORD_VIEWED_REQUEST'
    )
  );
end;
$$;

create function public.coord_grant_reveals(p_request_id uuid, p_extra integer, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_bonus integer;
begin
  perform private.require_coordinator();
  if p_extra is null or p_extra < 1 or p_extra > private.setting_int('coordinator_max_grant') then
    raise exception 'INVALID_GRANT' using errcode = '22023';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then
    raise exception 'REASON_REQUIRED' using errcode = '22023';
  end if;
  update private.blood_requests
  set bonus_reveals = bonus_reveals + p_extra, last_activity_at = private.now()
  where id = p_request_id and status = 'open' and bonus_reveals + p_extra <= 20
  returning bonus_reveals into v_bonus;
  if v_bonus is null then
    raise exception 'GRANT_NOT_APPLIED' using errcode = 'P0001';
  end if;
  perform private.audit('COORD_GRANTED_REVEALS', p_request_id, null,
    jsonb_build_object('extra', p_extra, 'reason', left(private.strip_long_numbers(p_reason), 200)));
  perform private.top_up_cards(p_request_id);
  return jsonb_build_object('bonus_reveals', v_bonus);
end;
$$;

create function public.coord_add_area(p_request_id uuid, p_area_id text)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_coordinator();
  if not exists (select 1 from public.areas where id = p_area_id and is_active) then
    raise exception 'INVALID_AREA' using errcode = '22023';
  end if;
  insert into private.request_areas (request_id, area_id, added_by) values (p_request_id, p_area_id, 'coordinator')
  on conflict do nothing;
  perform private.audit('COORD_ADDED_AREA', p_request_id, null, jsonb_build_object('area_id', p_area_id));
  perform private.top_up_cards(p_request_id);
  return private.request_snapshot(p_request_id) -> 'request';
end;
$$;

-- A coordinator calling a donor directly. Logged, one number at a time, no quota.
create function public.coord_reveal_donor(p_request_id uuid, p_donor_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_coordinator();
  if not exists (select 1 from private.request_cards where request_id = p_request_id and donor_id = p_donor_id)
     and not private.donor_eligible(p_donor_id, p_request_id, auth.uid(), private.now(), true) then
    raise exception 'DONOR_NOT_RELEVANT' using errcode = '42501';
  end if;
  perform private.audit('COORD_CONTACT_REVEALED', p_request_id, p_donor_id, '{}'::jsonb);
  return jsonb_build_object(
    'first_name', (select first_name from private.donors where id = p_donor_id),
    'phone', (select phone_e164 from private.donor_contacts where donor_id = p_donor_id)
  );
end;
$$;

create function public.coord_review_items()
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_coordinator();
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', i.id, 'kind', i.kind, 'donor_id', i.donor_id, 'request_id', i.request_id,
      'subject_user_id', i.subject_user_id, 'note', i.note, 'created_at', i.created_at,
      'donor_status', d.status
    ) order by i.created_at), '[]'::jsonb)
    from private.review_items i left join private.donors d on d.id = i.donor_id
    where i.status = 'open'
  );
end;
$$;

create function public.coord_suspend_student(p_user_id uuid, p_days integer, p_reason text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_coordinator();
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then
    raise exception 'REASON_REQUIRED' using errcode = '22023';
  end if;
  update private.student_verifications
  set suspended_until = case when p_days is null then null else private.now() + make_interval(days => p_days) end,
      banned_at = case when p_days is null then private.now() else banned_at end,
      suspension_reason = left(private.strip_long_numbers(p_reason), 300),
      updated_at = private.now()
  where user_id = p_user_id;
  perform private.audit(case when p_days is null then 'STUDENT_BANNED' else 'STUDENT_SUSPENDED' end, null, null,
    jsonb_build_object('days', p_days));
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges: private stays closed, public RPCs only for signed-in users.
-- ---------------------------------------------------------------------------
revoke all on all tables in schema private from public, anon, authenticated;
revoke all on all functions in schema private from public, anon, authenticated;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.create_blood_request(text, text, integer, uuid, timestamptz)',
    'public.get_my_request(uuid)',
    'public.reveal_donor_contact(uuid, uuid)',
    'public.report_contact_outcome(uuid, text, integer)',
    'public.close_blood_request(uuid, text)',
    'public.request_help(uuid, text)',
    'public.add_nearby_area(uuid, text)',
    'public.coord_open_requests()',
    'public.coord_request_timeline(uuid)',
    'public.coord_grant_reveals(uuid, integer, text)',
    'public.coord_add_area(uuid, text)',
    'public.coord_reveal_donor(uuid, uuid)',
    'public.coord_review_items()',
    'public.coord_suspend_student(uuid, integer, text)'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;
