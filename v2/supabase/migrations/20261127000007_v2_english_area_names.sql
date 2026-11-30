-- The site is in English (D11): area names in request snapshots and the coordinator list
-- now come from areas.name_en, under neutral keys ("name", "area_name").
-- Same signatures and logic as migration 02; only the area name column and keys change.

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
        'hospital', h.name, 'area_name', a.name_en,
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
