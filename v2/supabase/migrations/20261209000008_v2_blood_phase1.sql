-- UIUSSC v2 / 008 blood service phase 1
-- 1. Request details: why blood is needed, relation to the patient, attendant's phone, ward.
-- 2. Search widens in steps: hospital area -> all nearby areas -> all of Dhaka, each step only
--    after the current one has no free donor left (no one can jump to the whole list).
-- 3. "Wrong number" needs two different students within 90 days before a number is hidden;
--    one report lowers priority and opens a review. A self-registered number that no one has
--    reached yet is hidden on the first report. Any answered call confirms the number.
-- 4. Coordinators can close review items (confirm ok / remove donor / dismiss).
-- 5. Donors can register themselves after an email login (one registration per account).


alter table private.blood_requests
  add column reason text check (reason in ('surgery', 'thalassemia', 'delivery', 'accident', 'dengue', 'cancer', 'anaemia', 'other')),
  add column patient_relation text check (patient_relation in ('self', 'family', 'friend', 'classmate', 'other')),
  add column attendant_phone text check (attendant_phone ~ '^\+8801[0-9]{9}$'),
  add column ward text check (char_length(ward) <= 60),
  add column search_level text not null default 'hospital' check (search_level in ('hospital', 'nearby', 'city'));

alter table private.request_areas drop constraint request_areas_added_by_check;
alter table private.request_areas add constraint request_areas_added_by_check
  check (added_by in ('hospital', 'nearby', 'city', 'coordinator'));

alter table private.donors
  add column phone_confirmed_at timestamptz,
  add column registered_by uuid unique references auth.users (id) on delete set null;



-- True when the requester has no free, unopened card left (busy and resting donors do not count).
create function private.search_exhausted(p_request uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select not exists (
    select 1 from private.request_cards c
    join private.donors dn on dn.id = c.donor_id
    where c.request_id = p_request and c.retired_at is null
      and not exists (select 1 from private.contact_reveals x where x.card_id = c.id)
      and not private.held_by_other(c.donor_id, p_request, private.now())
      and (dn.rest_until is null or dn.rest_until <= private.now())
  )
$$;

create function private.search_level(p_request uuid)
returns text language sql stable security definer set search_path = '' as $$
  select search_level from private.blood_requests where id = p_request
$$;

-- Moves the search one step out: hospital area -> all nearby areas -> all of Dhaka.
create function private.expand_search_step(p_request uuid)
returns text language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
  v_next text;
begin
  select * into r from private.blood_requests where id = p_request;
  v_next := case when r.search_level = 'hospital'
                      and exists (select 1 from public.area_neighbors n join public.areas a on a.id = n.neighbor_id and a.is_active
                                  where n.area_id = r.area_id)
                 then 'nearby' else 'city' end;
  if v_next = 'nearby' then
    insert into private.request_areas (request_id, area_id, added_by)
    select r.id, n.neighbor_id, 'nearby'
    from public.area_neighbors n join public.areas a on a.id = n.neighbor_id and a.is_active
    where n.area_id = r.area_id
    on conflict do nothing;
  else
    insert into private.request_areas (request_id, area_id, added_by)
    select r.id, a.id, 'city' from public.areas a where a.is_active
    on conflict do nothing;
  end if;
  update private.blood_requests set search_level = v_next where id = r.id;
  return v_next;
end;
$$;

create function public.expand_search(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  r private.blood_requests;
  v_level text;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('blood-requester:' || auth.uid()::text, 0));
  r := private.require_own_open_request(p_request_id);
  if r.status <> 'open' then
    raise exception 'REQUEST_CLOSED' using errcode = 'P0001';
  end if;
  perform private.top_up_cards(r.id);
  if private.search_level(r.id) = 'city' then
    raise exception 'ALREADY_CITY_WIDE' using errcode = 'P0001';
  end if;
  if not private.search_exhausted(r.id) then
    raise exception 'DONORS_STILL_AVAILABLE' using errcode = 'P0001',
      hint = 'Call the donors already on your cards first.';
  end if;
  v_level := private.expand_search_step(r.id);
  update private.blood_requests set last_activity_at = private.now() where id = r.id;
  perform private.audit('SEARCH_EXPANDED', r.id, null, jsonb_build_object('level', v_level));
  perform private.top_up_cards(r.id);
  return private.request_snapshot(r.id);
end;
$$;

-- Adding single nearby areas follows the same rule as expand_search.
create or replace function public.add_nearby_area(p_request_id uuid, p_area_id text)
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
  perform private.top_up_cards(r.id);
  if not private.search_exhausted(r.id) then
    raise exception 'DONORS_STILL_AVAILABLE' using errcode = 'P0001';
  end if;
  insert into private.request_areas (request_id, area_id, added_by) values (r.id, p_area_id, 'nearby')
  on conflict do nothing;
  update private.blood_requests set last_activity_at = private.now() where id = r.id;
  perform private.audit('NEARBY_AREA_ADDED', r.id, null, jsonb_build_object('area_id', p_area_id));
  perform private.top_up_cards(r.id);
  return private.request_snapshot(r.id);
end;
$$;


create or replace function private.request_snapshot(p_request uuid)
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
        select coalesce(jsonb_agg(a.name_en order by a.name_en), '[]'::jsonb)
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
      'areas', (select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name_en, 'added_by', ra.added_by)), '[]'::jsonb)
                from private.request_areas ra join public.areas a on a.id = ra.area_id where ra.request_id = r.id),
      'help_requested_at', r.help_requested_at,
      'reason', r.reason,
      'patient_relation', r.patient_relation,
      'ward', r.ward,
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
      select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'name', a.name_en) order by a.name_en), '[]'::jsonb)
      from public.area_neighbors n join public.areas a on a.id = n.neighbor_id and a.is_active
      where n.area_id = r.area_id
        and not exists (select 1 from private.request_areas ra where ra.request_id = r.id and ra.area_id = n.neighbor_id)
    ),
    'search', jsonb_build_object(
      'level', private.search_level(r.id),
      'can_expand', r.status = 'open' and private.search_level(r.id) <> 'city' and private.search_exhausted(r.id)
    ),
    'cards', v_cards
  );
end;
$$;


create or replace function public.coord_open_requests()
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
        'hospital', h.name, 'area_name', a.name_en, 'reason', r.reason,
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


create or replace function public.coord_request_timeline(p_request_id uuid)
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
    'details', jsonb_build_object('reason', r.reason, 'patient_relation', r.patient_relation,
                                  'attendant_phone', r.attendant_phone, 'ward', r.ward),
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


create or replace function public.report_contact_outcome(p_reveal_id uuid, p_outcome text, p_callback_minutes integer default null)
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
      -- Two different students (90 days), or an unreached self-registered number, hide it.
      if exists (select 1 from private.donors where id = x.donor_id and source = 'self_registration' and phone_confirmed_at is null)
         or (select count(distinct cr.requester_id) from private.contact_reveals cr
             where cr.donor_id = x.donor_id and cr.outcome = 'wrong_number' and cr.outcome_at > v_now - interval '90 days') >= 2 then
        update private.donor_contacts set phone_status = 'reported_wrong', updated_at = v_now where donor_id = x.donor_id;
      else
        update private.donors
        set low_priority_until = greatest(coalesce(low_priority_until, v_now), v_now + interval '30 days'), updated_at = v_now
        where id = x.donor_id;
      end if;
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

  -- Someone answered: the number reaches a person.
  if p_outcome in ('call_back', 'not_today', 'wrong_area', 'recently_donated', 'agreed', 'donated') then
    update private.donors set phone_confirmed_at = coalesce(phone_confirmed_at, v_now) where id = x.donor_id;
  end if;

  update private.blood_requests set last_activity_at = v_now where id = x.request_id;
  perform private.audit('CONTACT_OUTCOME', x.request_id, x.donor_id, jsonb_build_object('outcome', p_outcome));
  perform private.top_up_cards(x.request_id);
  return private.request_snapshot(x.request_id);
end;
$$;


drop function public.create_blood_request(text, text, integer, uuid, timestamptz);

create function public.create_blood_request(
  p_blood_group text, p_component text, p_units integer, p_hospital_id uuid, p_needed_at timestamptz,
  p_reason text, p_patient_relation text, p_attendant_phone text default null, p_ward text default null
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_snap jsonb;
  v_phone text;
begin
  perform private.require_blood_service_open();
  if p_reason is null or p_reason not in ('surgery', 'thalassemia', 'delivery', 'accident', 'dengue', 'cancer', 'anaemia', 'other')
     or p_patient_relation is null or p_patient_relation not in ('self', 'family', 'friend', 'classmate', 'other') then
    raise exception 'REQUEST_DETAILS_REQUIRED' using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_attendant_phone, '')), '') is not null then
    v_phone := private.normalize_bd_phone(p_attendant_phone);
    if v_phone is null then
      raise exception 'INVALID_PHONE' using errcode = '22023';
    end if;
  end if;
  v_snap := private.create_blood_request_impl(p_blood_group, p_component, p_units, p_hospital_id, p_needed_at);
  update private.blood_requests
  set reason = p_reason, patient_relation = p_patient_relation, attendant_phone = v_phone,
      ward = nullif(left(private.strip_long_numbers(btrim(coalesce(p_ward, ''))), 60), '')
  where id = (v_snap -> 'request' ->> 'id')::uuid;
  return private.request_snapshot((v_snap -> 'request' ->> 'id')::uuid);
end;
$$;


create or replace function public.coord_review_items()
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  perform private.require_coordinator();
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', i.id, 'kind', i.kind, 'donor_id', i.donor_id, 'request_id', i.request_id,
      'subject_user_id', i.subject_user_id, 'note', i.note, 'created_at', i.created_at,
      'donor_status', d.status, 'donor_name', d.first_name, 'blood_group', d.blood_group, 'donor_source', d.source
    ) order by i.created_at), '[]'::jsonb)
    from private.review_items i left join private.donors d on d.id = i.donor_id
    where i.status = 'open'
  );
end;
$$;


-- Closing a review item. confirm_ok: the donor was checked and is fine again.
-- remove: the donor leaves the list for good (number suppressed). dismiss: no change.
create function public.coord_resolve_review(p_item_id uuid, p_action text, p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  i private.review_items;
begin
  perform private.require_coordinator();
  if p_action not in ('confirm_ok', 'remove', 'dismiss') then
    raise exception 'INVALID_ACTION' using errcode = '22023';
  end if;
  select * into i from private.review_items where id = p_item_id and status = 'open' for update;
  if not found then
    raise exception 'REVIEW_NOT_FOUND' using errcode = 'P0002';
  end if;

  if i.donor_id is not null and p_action = 'confirm_ok' then
    update private.donor_contacts set phone_status = 'ok', updated_at = private.now() where donor_id = i.donor_id;
    update private.donors
    set low_priority_until = null,
        phone_confirmed_at = coalesce(phone_confirmed_at, private.now()),
        status = case when status = 'needs_review' and consent_direct_share then 'active' else status end,
        review_reason = case when status = 'needs_review' then null else review_reason end,
        unavailable_until = case when unavailable_reason = 'reported_recent_donation' and i.kind = 'recent_donation_confirm'
                                 then null else unavailable_until end,
        unavailable_reason = case when unavailable_reason = 'reported_recent_donation' and i.kind = 'recent_donation_confirm'
                                  then null else unavailable_reason end,
        updated_at = private.now()
    where id = i.donor_id;
  elsif i.donor_id is not null and p_action = 'remove' then
    perform private.withdraw_donor(i.donor_id);
  end if;

  update private.review_items
  set status = 'resolved', resolved_at = private.now(), resolved_by = auth.uid(),
      resolution = p_action || coalesce(': ' || nullif(left(private.strip_long_numbers(btrim(coalesce(p_note, ''))), 200), ''), '')
  where id = i.id;
  perform private.audit('REVIEW_RESOLVED', i.request_id, i.donor_id, jsonb_build_object('kind', i.kind, 'action', p_action));
  return public.coord_review_items();
end;
$$;

-- A coordinator checking a reported donor by phone. Logged, one number.
create function public.coord_review_contact(p_item_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  i private.review_items;
begin
  perform private.require_coordinator();
  select * into i from private.review_items where id = p_item_id and status = 'open';
  if not found or i.donor_id is null then
    raise exception 'REVIEW_NOT_FOUND' using errcode = 'P0002';
  end if;
  perform private.audit('COORD_CONTACT_REVEALED', i.request_id, i.donor_id, jsonb_build_object('review', i.kind));
  return jsonb_build_object(
    'first_name', (select first_name from private.donors where id = i.donor_id),
    'phone', (select phone_e164 from private.donor_contacts where donor_id = i.donor_id)
  );
end;
$$;


-- Donor self-registration after an email login. One registration per account.
-- Returns a personal link token for the donor page (shown once, only its hash is stored).
create function public.register_as_donor(
  p_first_name text, p_blood_group text, p_phone text, p_area_ids text[],
  p_last_donation_date date, p_consent boolean
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_confirmed timestamptz;
  v_id uuid;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('donor-register:' || v_uid::text, 0));
  select u.email, u.email_confirmed_at into v_email, v_confirmed from auth.users u where u.id = v_uid;
  if v_confirmed is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;

  select id into v_id from private.donors where registered_by = v_uid and status <> 'withdrawn';
  if v_id is not null then
    return jsonb_build_object('token', private.issue_donor_token(v_id), 'existing', true);
  end if;

  if not coalesce(p_consent, false) then
    raise exception 'CONSENT_REQUIRED' using errcode = '22023';
  end if;
  if char_length(btrim(coalesce(p_first_name, ''))) not between 1 and 40 then
    raise exception 'NAME_REQUIRED' using errcode = '22023';
  end if;
  if p_blood_group is null or p_blood_group not in ('A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-') then
    raise exception 'INVALID_GROUP' using errcode = '22023';
  end if;
  if coalesce(array_length(p_area_ids, 1), 0) = 0 then
    raise exception 'AREAS_REQUIRED' using errcode = '22023';
  end if;
  if exists (select 1 from unnest(p_area_ids) a where not exists (select 1 from public.areas where id = a and is_active)) then
    raise exception 'INVALID_AREA' using errcode = '22023';
  end if;
  if p_last_donation_date is not null and p_last_donation_date > (private.now() at time zone 'Asia/Dhaka')::date then
    raise exception 'INVALID_DATE' using errcode = '22023';
  end if;

  v_id := private.add_donor(p_first_name, p_blood_group, p_phone, v_email, p_area_ids, p_last_donation_date,
                            true, private.setting_bool('use_fictional_donors'), 'self_registration');
  if v_id is null then
    raise exception 'PHONE_REMOVED_EARLIER' using errcode = 'P0001',
      hint = 'This number was removed at its owner''s request. Contact the club to add it again.';
  end if;
  update private.donors set registered_by = v_uid where id = v_id;
  perform private.audit('DONOR_SELF_REGISTERED', null, v_id, jsonb_build_object('blood_group', p_blood_group));
  return jsonb_build_object('token', private.issue_donor_token(v_id), 'existing', false);
end;
$$;

create function public.my_donor_link()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  if auth.uid() is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  select id into v_id from private.donors where registered_by = auth.uid() and status <> 'withdrawn';
  if v_id is null then
    return jsonb_build_object('registered', false);
  end if;
  return jsonb_build_object('registered', true, 'token', private.issue_donor_token(v_id));
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------
revoke all on all functions in schema private from public, anon, authenticated;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.create_blood_request(text, text, integer, uuid, timestamptz, text, text, text, text)',
    'public.expand_search(uuid)',
    'public.add_nearby_area(uuid, text)',
    'public.report_contact_outcome(uuid, text, integer)',
    'public.coord_open_requests()',
    'public.coord_request_timeline(uuid)',
    'public.coord_review_items()',
    'public.coord_resolve_review(uuid, text, text)',
    'public.coord_review_contact(uuid)',
    'public.register_as_donor(text, text, text, text[], date, boolean)',
    'public.my_donor_link()'
  ] loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;
