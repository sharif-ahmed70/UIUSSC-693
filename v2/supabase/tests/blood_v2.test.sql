-- UIUSSC v2 blood service: behaviour, limits and privacy tests (pgTAP).
-- Runs inside one transaction and rolls back. Uses a movable clock (app.fake_now).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select * from no_plan();

-- ---------------------------------------------------------------------------
-- Test helpers
-- ---------------------------------------------------------------------------
create schema tests;
grant usage on schema tests to anon, authenticated;

create function tests.at(p text) returns void language sql as $$
  select set_config('app.fake_now', p, true)
$$;
create function tests.as_user(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true),
         set_config('request.jwt.claim.sub', p::text, true)
$$;
create function tests.req_of(p_user uuid) returns uuid language sql security definer as $$
  select id from private.blood_requests where requester_id = p_user order by created_at desc limit 1
$$;
create function tests.ref_of(p_user uuid) returns text language sql security definer as $$
  select ref from private.blood_requests where id = tests.req_of(p_user)
$$;
create function tests.unopened_card(p_user uuid) returns uuid language sql security definer as $$
  select c.id from private.request_cards c
  where c.request_id = tests.req_of(p_user) and c.retired_at is null
    and not exists (select 1 from private.contact_reveals x where x.card_id = c.id)
  order by c.position limit 1
$$;
create function tests.donor(p_name text) returns uuid language sql security definer as $$
  select id from private.donors where first_name = p_name
$$;
create function tests.card(p_user uuid, p_name text) returns uuid language sql security definer as $$
  select c.id from private.request_cards c join private.donors d on d.id = c.donor_id
  where c.request_id = tests.req_of(p_user) and d.first_name = p_name
$$;
create function tests.reveal_of(p_user uuid, p_name text) returns uuid language sql security definer as $$
  select x.id from private.contact_reveals x join private.donors d on d.id = x.donor_id
  where x.request_id = tests.req_of(p_user) and d.first_name = p_name
$$;
create function tests.card_donors(p_user uuid) returns text language sql security definer as $$
  select coalesce(string_agg(d.first_name, ',' order by c.position), '')
  from private.request_cards c join private.donors d on d.id = c.donor_id
  where c.request_id = tests.req_of(p_user) and c.retired_at is null
$$;
create function tests.card_state(p_snapshot jsonb, p_card uuid) returns text language sql as $$
  select e ->> 'state' from jsonb_array_elements(p_snapshot -> 'cards') e where (e ->> 'card_id')::uuid = p_card
$$;
create function tests.hospital(p_name text) returns uuid language sql security definer as $$
  select id from public.hospitals where name = p_name
$$;
create function tests.add_user(p_id uuid, p_email text) returns void language sql security definer as $$
  insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, created_at, updated_at,
                          raw_app_meta_data, raw_user_meta_data)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated', p_email, now(), now(), now(),
          '{}'::jsonb, '{}'::jsonb)
$$;
-- Opens the first available card, waits 61 s, reports "no answer"; repeats p_n times.
create function tests.cycle(p_user uuid, p_n integer, p_start timestamptz) returns text language plpgsql as $$
declare
  v jsonb;
  r jsonb;
  v_card uuid;
begin
  perform tests.as_user(p_user);
  for i in 1 .. p_n loop
    perform tests.at((p_start + (i - 1) * interval '2 minutes')::text);
    v := public.get_my_request(null);
    select (e ->> 'card_id')::uuid into v_card from jsonb_array_elements(v -> 'cards') e
    where e ->> 'state' = 'available' order by (e ->> 'position')::integer limit 1;
    if v_card is null then
      return 'no_card:' || coalesce(v -> 'next_reveal' ->> 'reason', '?') || ':' || i;
    end if;
    r := public.reveal_donor_contact(tests.req_of(p_user), v_card);
    if r ->> 'status' <> 'ok' then
      return (r ->> 'status') || ':' || i;
    end if;
    perform tests.at((p_start + (i - 1) * interval '2 minutes' + interval '61 seconds')::text);
    perform public.report_contact_outcome((r ->> 'reveal_id')::uuid, 'no_answer');
  end loop;
  return 'ok:' || p_n;
end;
$$;
grant execute on all functions in schema tests to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Fixture: clean fictional pool, users, donors
-- ---------------------------------------------------------------------------
update private.settings set value = 'true'
where key in ('allow_fake_clock', 'use_fictional_donors', 'allow_test_phone_prefix', 'blood_self_service_open');
delete from private.donors;
select tests.at('2026-12-01 09:00:00+06');

select tests.add_user('a0000000-0000-4000-8000-00000000000a', 'a@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-00000000000b', 'b@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-00000000000c', 'c@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-00000000000d', 'd@gmail.com');
select tests.add_user('a0000000-0000-4000-8000-00000000000e', 'coordinator@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-00000000000f', 'm@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000010', 'n@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000011', 'p@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000021', 'r1@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000022', 'r2@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000023', 'r3@bscse.uiu.ac.bd');
insert into private.user_roles (user_id, role) values ('a0000000-0000-4000-8000-00000000000e', 'blood_coordinator');

-- Scenario donors: four eligible B+ in Mirpur, ordered by when their number was last shared.
select private.add_donor('D' || i, 'B+', '0100000010' || i, null, array['mirpur'], null, true, true, 'fictional_seed')
from generate_series(1, 4) i;
update private.donors set last_shared_at = case first_name
  when 'D1' then null
  when 'D2' then timestamptz '2026-12-01 09:00+06' - interval '150 days'
  when 'D3' then timestamptz '2026-12-01 09:00+06' - interval '60 days'
  when 'D4' then timestamptz '2026-12-01 09:00+06' - interval '21 days' end
where first_name like 'D_';
-- Must never be offered for the scenario: wrong area, wrong group, no consent, real (non-fictional).
select private.add_donor('X-area', 'B+', '01000000201', null, array['uttara'], null, true, true, 'fictional_seed');
select private.add_donor('X-group', 'A+', '01000000202', null, array['mirpur'], null, true, true, 'fictional_seed');
select private.add_donor('X-consent', 'B+', '01000000203', null, array['mirpur'], null, false, true, 'fictional_seed');
select private.add_donor('X-real', 'B+', '01000000204', null, array['mirpur'], null, true, false, 'import');

-- ---------------------------------------------------------------------------
-- 1. Verification
-- ---------------------------------------------------------------------------
set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-00000000000d');
select throws_ok($$ select public.verify_student_by_email('Gmail User', '2021000009', '01000000009') $$,
  '42501', 'UIU_STUDENT_EMAIL_REQUIRED', 'Non-UIU email cannot verify');

select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select throws_ok($$ select public.verify_student_by_email('Student A', '2021000001', '12345') $$,
  '22023', 'INVALID_PHONE', 'Invalid phone is rejected');
select lives_ok($$ select public.verify_student_by_email('Student A', '2021000001', '01000000001') $$, 'A verifies with UIU email');
select ok((public.my_status() ->> 'verified')::boolean, 'A is verified');

select tests.as_user('a0000000-0000-4000-8000-000000000011');
select throws_ok($$ select public.verify_student_by_email('Someone', '2021000001', '01000000011') $$,
  'P0001', 'STUDENT_ID_IN_USE', 'One student ID cannot back two accounts');

select tests.as_user('a0000000-0000-4000-8000-00000000000c');
select throws_ok($$ select public.create_blood_request('B+', 'whole_blood', 1, tests.hospital('Example Hospital 1'), '2026-12-01 16:00+06', 'surgery', 'family') $$,
  '42501', 'NOT_VERIFIED', 'Unverified student cannot request numbers');

select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select public.verify_student_by_email('Student B', '2021000002', '01000000002');
select tests.as_user('a0000000-0000-4000-8000-00000000000f');
select public.verify_student_by_email('Student M', '2021000006', '01000000006');
select tests.as_user('a0000000-0000-4000-8000-000000000010');
select public.verify_student_by_email('Student N', '2021000010', '01000000010');
select tests.as_user('a0000000-0000-4000-8000-000000000021');
select public.verify_student_by_email('Student R1', '2021000021', '01000000021');
select tests.as_user('a0000000-0000-4000-8000-000000000022');
select public.verify_student_by_email('Student R2', '2021000022', '01000000022');
select tests.as_user('a0000000-0000-4000-8000-000000000023');
select public.verify_student_by_email('Student R3', '2021000023', '01000000023');

-- ---------------------------------------------------------------------------
-- 2. Privacy: private data is unreachable from the API roles
-- ---------------------------------------------------------------------------
select throws_ok($$ select * from private.donor_contacts $$, '42501', null, 'Signed-in user cannot read donor contacts');
select throws_ok($$ select * from private.donors $$, '42501', null, 'Signed-in user cannot read donors');
select throws_ok($$ select * from private.contact_reveals $$, '42501', null, 'Signed-in user cannot read reveal log');
reset role;
set local role anon;
select throws_ok($$ select * from private.donor_contacts $$, '42501', null, 'Anonymous visitor cannot read donor contacts');
select throws_ok($$ select public.reveal_donor_contact(gen_random_uuid(), gen_random_uuid()) $$, '42501', null,
  'Anonymous visitor cannot call reveal');
reset role;
select is((select count(*)::integer from information_schema.columns
           where table_schema = 'public' and column_name ~* '(phone|email)'), 0, 'No public table has a phone or email column');
select throws_ok($$ insert into private.audit_events (action, detail, created_at) values ('X', '{"note":"01712345678"}', now()) $$,
  '23514', null, 'Audit log refuses raw phone numbers');

-- ---------------------------------------------------------------------------
-- 3. Scenario: two students, B+, four eligible donors, one no-answer, one recently donated
-- ---------------------------------------------------------------------------
set local role authenticated;

-- 10:00 A requests
select tests.at('2026-12-01 10:00:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select lives_ok($$ select public.create_blood_request('B+', 'whole_blood', 1, tests.hospital('Example Hospital 1'), '2026-12-01 16:00+06', 'surgery', 'family') $$,
  '10:00 A creates a request');
select is(tests.card_donors('a0000000-0000-4000-8000-00000000000a'), 'D1,D2,D3',
  'A gets three cards: never-shared first, then longest unshared; mismatches excluded');
select ok(position('+880' in public.get_my_request(null)::text) = 0, 'Card list contains no phone number');
select throws_ok($$ select public.create_blood_request('B+', 'whole_blood', 1, tests.hospital('Example Hospital 1'), '2026-12-01 16:00+06', 'surgery', 'family') $$,
  'P0001', 'ONE_OPEN_REQUEST', 'A cannot open a second request to bypass limits');

-- 10:02 B requests
select tests.at('2026-12-01 10:02:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select public.create_blood_request('B+', 'whole_blood', 1, tests.hospital('Example Hospital 2'), '2026-12-01 18:00+06', 'surgery', 'family');
select is(tests.card_donors('a0000000-0000-4000-8000-00000000000b'), 'D4,D1,D2',
  'B sees D4 first because D1-D3 are already on A''s cards; cards do not lock anyone');

-- 10:03 A opens D1
select tests.at('2026-12-01 10:03:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D1')) ->> 'phone',
  '+8801000000101', '10:03 A opens D1 and receives exactly that number');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D2')) ->> 'status',
  'outcome_pending', 'A must report D1''s outcome before opening D2 (one at a time)');

select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select is(tests.card_state(public.get_my_request(null), tests.card('a0000000-0000-4000-8000-00000000000b', 'D1')),
  'busy', 'B sees D1 as busy while A is calling');
select is(tests.card_donors('a0000000-0000-4000-8000-00000000000b'), 'D4,D1,D2,D3', 'B gets D3 as a replacement card');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000b'),
                                      tests.card('a0000000-0000-4000-8000-00000000000b', 'D1')) ->> 'status',
  'busy', 'B cannot open D1 while A holds it');

-- 10:03:30 too early for "no answer"
select tests.at('2026-12-01 10:03:30+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select throws_ok($$ select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D1'), 'no_answer') $$,
  'P0001', 'TOO_SOON', '"No answer" is refused within the first minute');

-- 10:04 B opens D4
select tests.at('2026-12-01 10:04:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000b'),
                                      tests.card('a0000000-0000-4000-8000-00000000000b', 'D4')) ->> 'status', 'ok', '10:04 B opens D4');

-- 10:05 A: D1 no answer, opens D2
select tests.at('2026-12-01 10:05:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select lives_ok($$ select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D1'), 'no_answer') $$,
  '10:05 A reports D1 did not answer');
reset role;
select is((select rest_until from private.donors where first_name = 'D1'), '2026-12-01 10:25:00+06'::timestamptz,
  'D1 rests for other requesters until 10:25');
select is((select count(*)::integer from private.donor_holds where donor_id = tests.donor('D1')), 0, 'D1 hold released');
select is((select status from private.donors where first_name = 'D1'), 'active', 'No-answer does not change D1''s long-term state');
set local role authenticated;
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D2')) ->> 'status', 'ok', '10:05 A opens D2');

-- 10:07 A: D2 recently donated, opens D3
select tests.at('2026-12-01 10:07:00+06');
select lives_ok($$ select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D2'), 'recently_donated') $$,
  '10:07 A reports D2 donated recently');
reset role;
select is((select unavailable_until from private.donors where first_name = 'D2'),
  '2026-12-01 10:07:00+06'::timestamptz + interval '120 days', 'D2 paused for 120 days everywhere');
select ok(exists (select 1 from private.review_items where donor_id = tests.donor('D2') and kind = 'recent_donation_confirm'),
  'D2 is asked to confirm the date');
set local role authenticated;
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D3')) ->> 'status', 'ok', '10:07 A opens D3');
select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select is(tests.card_state(public.get_my_request(null), tests.card('a0000000-0000-4000-8000-00000000000b', 'D2')),
  null, 'D2 disappears from B''s cards');

-- 10:09 B: D4 agrees
select tests.at('2026-12-01 10:09:00+06');
select is((public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000b', 'D4'), 'agreed')
           -> 'progress' ->> 'still_needed')::integer, 0, '10:09 D4 agrees; B needs nobody else');
reset role;
select is((select expires_at from private.donor_holds where donor_id = tests.donor('D4')),
  '2026-12-02 00:00:00+06'::timestamptz, 'D4 stays held for B until 6 h after needed time');
set local role authenticated;

-- 10:10 A: D3 asks for a call back in 30 minutes
select tests.at('2026-12-01 10:10:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select lives_ok($$ select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D3'), 'call_back', 30) $$,
  '10:10 D3 asks for a call back');

-- 10:15 retry D1 too early
select tests.at('2026-12-01 10:15:00+06');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D1')) ->> 'status',
  'retry_later', 'A may retry D1 only after 15 minutes');

-- 10:20 A retries D1: free, still no answer
select tests.at('2026-12-01 10:20:00+06');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D1')) ->> 'counted',
  'false', '10:20 retrying D1 does not use quota');
select tests.at('2026-12-01 10:21:00+06');
select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D1'), 'no_answer');
select is((public.get_my_request(null) -> 'quota' ->> 'daily_used')::integer, 3, 'A has used 3 numbers');
select is(public.get_my_request(null) -> 'next_reveal' ->> 'reason', 'no_available_donor',
  '10:21 nobody else is free; A is told so');
select ok((public.get_my_request(null) -> 'nearby_areas')::text like '%Pallabi%', 'A is offered nearby areas');

-- Another student at 10:21 sees nobody: D1 resting, D2 paused, D3 and D4 held
select tests.as_user('a0000000-0000-4000-8000-000000000010');
select public.create_blood_request('B+', 'whole_blood', 1, tests.hospital('Example Hospital 1'), '2026-12-01 20:00+06', 'surgery', 'family');
select is(tests.card_donors('a0000000-0000-4000-8000-000000000010'), '', 'N gets no card while every donor is busy or resting');

-- 10:22 A asks for help (no need to exhaust five numbers)
select tests.at('2026-12-01 10:22:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select ok(public.request_help(tests.req_of('a0000000-0000-4000-8000-00000000000a'), 'No one answers, call 01712345678')
          -> 'request' ->> 'help_requested_at' is not null, '10:22 A requests help');
reset role;
select ok((select help_note from private.blood_requests where id = tests.req_of('a0000000-0000-4000-8000-00000000000a')) !~ '[0-9]{10}',
  'Phone numbers typed into the help note are removed');
set local role authenticated;

select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select throws_ok($$ select public.coord_request_timeline(tests.req_of('a0000000-0000-4000-8000-00000000000a')) $$,
  '42501', 'NOT_AUTHORIZED', 'A student cannot read the coordinator timeline');
select throws_ok($$ select public.get_my_request(tests.req_of('a0000000-0000-4000-8000-00000000000a')) $$,
  '42501', 'REQUEST_NOT_FOUND', 'B cannot read A''s request');
select throws_ok($$ select public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000b'),
                                                       tests.card('a0000000-0000-4000-8000-00000000000a', 'D3')) $$,
  '42501', 'CARD_NOT_FOUND', 'B cannot open a card from A''s request');

select tests.as_user('a0000000-0000-4000-8000-00000000000e');
select is((public.coord_open_requests() -> 0 ->> 'ref'),
  tests.ref_of('a0000000-0000-4000-8000-00000000000a'),
  'Coordinator sees the help request first');
select is(jsonb_array_length(public.coord_request_timeline(tests.req_of('a0000000-0000-4000-8000-00000000000a')) -> 'contacts'), 3,
  'Coordinator timeline shows all three contacts with outcomes');
select ok(public.coord_request_timeline(tests.req_of('a0000000-0000-4000-8000-00000000000a'))::text !~ '0100000010[1-4]',
  'Coordinator timeline contains no donor phone number');

-- 10:40 A calls D3 back: agrees; 15:00 donated
select tests.at('2026-12-01 10:40:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000a'),
                                      tests.card('a0000000-0000-4000-8000-00000000000a', 'D3')) ->> 'counted',
  'false', '10:40 calling D3 back does not use quota');
select is(public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D3'), 'agreed')
          -> 'next_reveal' ->> 'reason', 'not_needed', 'D3 agrees; A needs nobody else');

-- 10:42 D1 has rested; it is offered to N (D3 and D4 stay held for A and B)
select tests.at('2026-12-01 10:42:00+06');
select tests.as_user('a0000000-0000-4000-8000-000000000010');
select public.get_my_request(null);
select is(tests.card_donors('a0000000-0000-4000-8000-000000000010'), 'D1', 'At 10:42 D1 has rested and is offered to N');
select public.close_blood_request(tests.req_of('a0000000-0000-4000-8000-000000000010'), 'arranged_elsewhere');

select tests.at('2026-12-01 15:00:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000a', 'D3'), 'donated')
          -> 'request' ->> 'status', 'fulfilled', '15:00 donation completed, request closes');

-- 18:30 B: donated
select tests.at('2026-12-01 18:30:00+06');
select tests.as_user('a0000000-0000-4000-8000-00000000000b');
select is(public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-00000000000b', 'D4'), 'donated')
          -> 'request' ->> 'status', 'fulfilled', '18:30 B''s request fulfilled');
reset role;
select is((select count(*)::integer from private.donor_holds), 0, 'No holds remain after both requests close');
select is((select unavailable_reason from private.donors where first_name = 'D4'), 'donated', 'D4 paused after donating');
select is((private.quota_for(tests.req_of('a0000000-0000-4000-8000-00000000000a')) ->> 'daily_used')::integer, 3, 'A used 3 numbers in total');
select is((private.quota_for(tests.req_of('a0000000-0000-4000-8000-00000000000b')) ->> 'daily_used')::integer, 1, 'B used 1 number in total');
select is((select count(*)::integer from private.audit_events where detail::text ~ '0100000010'), 0, 'Audit log holds no donor numbers');

-- ---------------------------------------------------------------------------
-- 4. Abuse limits: repeated "no answer" to harvest numbers
-- ---------------------------------------------------------------------------
select private.add_donor('E' || i, 'O+', '010000003' || lpad(i::text, 2, '0'), null, array['uttara'], null, true, true, 'fictional_seed')
from generate_series(1, 16) i;

set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-00000000000f');
select tests.at('2026-12-03 09:59:00+06');
select public.create_blood_request('O+', 'whole_blood', 1, tests.hospital('Example Hospital 5'), '2026-12-03 20:00+06', 'surgery', 'family');
select is(tests.cycle('a0000000-0000-4000-8000-00000000000f', 6, '2026-12-03 10:00+06'), 'no_card:daily_limit:6',
  'Five numbers per 24 h, then the next card is locked');
select tests.as_user('a0000000-0000-4000-8000-00000000000f');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-00000000000f'),
  tests.unopened_card('a0000000-0000-4000-8000-00000000000f')) ->> 'status',
  'daily_limit', 'Calling the API directly does not bypass the limit');

select tests.at('2026-12-03 10:30:00+06');
select public.close_blood_request(tests.req_of('a0000000-0000-4000-8000-00000000000f'), 'no_longer_needed');
select public.create_blood_request('O+', 'whole_blood', 1, tests.hospital('Example Hospital 5'), '2026-12-03 20:00+06', 'surgery', 'family');
select is(tests.cycle('a0000000-0000-4000-8000-00000000000f', 1, '2026-12-03 10:31+06'), 'no_card:daily_limit:1',
  'A new request does not reset the limit');

select tests.as_user('a0000000-0000-4000-8000-00000000000e');
select throws_ok($$ select public.coord_grant_reveals(tests.req_of('a0000000-0000-4000-8000-00000000000f'), 4, 'too many at once') $$,
  '22023', 'INVALID_GRANT', 'Coordinator cannot grant more than 3 at once');
select throws_ok($$ select public.coord_grant_reveals(tests.req_of('a0000000-0000-4000-8000-00000000000f'), 3, 'ok') $$,
  '22023', 'REASON_REQUIRED', 'Coordinator grant needs a reason');
select lives_ok($$ select public.coord_grant_reveals(tests.req_of('a0000000-0000-4000-8000-00000000000f'), 3, 'Confirmed real emergency by phone') $$,
  'Coordinator grants 3 extra numbers with a reason');
select is(tests.cycle('a0000000-0000-4000-8000-00000000000f', 4, '2026-12-03 11:00+06'), 'no_card:daily_limit:4',
  'Exactly three extra numbers become available');

select tests.as_user('a0000000-0000-4000-8000-00000000000f');
select tests.at('2026-12-04 12:00:00+06');
select public.close_blood_request(tests.req_of('a0000000-0000-4000-8000-00000000000f'), 'no_longer_needed');
select public.create_blood_request('O+', 'whole_blood', 1, tests.hospital('Example Hospital 5'), '2026-12-04 20:00+06', 'surgery', 'family');
select is(tests.cycle('a0000000-0000-4000-8000-00000000000f', 5, '2026-12-04 12:01+06'), 'no_card:monthly_limit:5',
  'Next day: the 30-day cap of 12 distinct numbers stops harvesting');

-- ---------------------------------------------------------------------------
-- 5. Multi-unit request: several numbers may be open at once, up to units still needed
-- ---------------------------------------------------------------------------
reset role;
select private.add_donor('F' || i, 'A-', '010000004' || lpad(i::text, 2, '0'), null, array['shahbag'], null, true, true, 'fictional_seed')
from generate_series(1, 4) i;
update private.donors set last_shared_at = '2026-11-20 10:00+06' where first_name = 'F4';
set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-000000000010');
select tests.at('2026-12-04 13:00:00+06');
select is((public.create_blood_request('A-', 'platelets', 3, tests.hospital('Example Hospital 3'), '2026-12-04 22:00+06', 'surgery', 'family')
           -> 'quota' ->> 'daily_limit')::integer, 9, 'Three units raise the 24 h limit to 9');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000010'),
                                      tests.card('a0000000-0000-4000-8000-000000000010', 'F1')) ->> 'status', 'ok', 'Open F1');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000010'),
                                      tests.card('a0000000-0000-4000-8000-000000000010', 'F2')) ->> 'status', 'ok', 'Open F2 at the same time');
select is(public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000010'),
                                      tests.card('a0000000-0000-4000-8000-000000000010', 'F3')) ->> 'status', 'ok', 'Open F3 at the same time');
select is(public.get_my_request(null) -> 'next_reveal' ->> 'reason', 'outcome_pending',
  'A fourth needs an outcome first');

-- ---------------------------------------------------------------------------
-- 6. Donor protection: at most 2 different students per donor per 7 days
-- ---------------------------------------------------------------------------
reset role;
select private.add_donor('G1', 'O-', '01000000501', null, array['badda'], null, true, true, 'fictional_seed');
set local role authenticated;
select tests.at('2026-12-05 10:00:00+06');
select tests.as_user('a0000000-0000-4000-8000-000000000021');
select public.create_blood_request('O-', 'whole_blood', 1, tests.hospital('Example Hospital 4'), '2026-12-05 20:00+06', 'surgery', 'family');
select is(tests.cycle('a0000000-0000-4000-8000-000000000021', 1, '2026-12-05 10:01+06'), 'ok:1', 'R1 reaches G1');
select tests.as_user('a0000000-0000-4000-8000-000000000022');
select tests.at('2026-12-05 10:30:00+06');
select public.create_blood_request('O-', 'whole_blood', 1, tests.hospital('Example Hospital 4'), '2026-12-05 20:00+06', 'surgery', 'family');
select is(tests.cycle('a0000000-0000-4000-8000-000000000022', 1, '2026-12-05 10:31+06'), 'ok:1', 'R2 reaches G1');
select tests.as_user('a0000000-0000-4000-8000-000000000023');
select tests.at('2026-12-05 11:00:00+06');
select public.create_blood_request('O-', 'whole_blood', 1, tests.hospital('Example Hospital 4'), '2026-12-05 20:00+06', 'surgery', 'family');
select is(tests.card_donors('a0000000-0000-4000-8000-000000000023'), '', 'A third student this week does not get G1');
select is(public.get_my_request(null) -> 'next_reveal' ->> 'reason', 'no_available_donor', 'R3 is told nobody is available');

-- ---------------------------------------------------------------------------
-- 7. Request expiry
-- ---------------------------------------------------------------------------
select tests.at('2026-12-06 09:00:00+06');
select is(public.get_my_request(null) -> 'request' ->> 'status', 'expired', 'Open request expires 12 h after needed time');

-- ---------------------------------------------------------------------------
-- 8. Donor self-service link
-- ---------------------------------------------------------------------------
reset role;
select set_config('tests.token', private.issue_donor_token(tests.donor('D1')), true);
set local role anon;
select throws_ok($$ select public.donor_portal('not-a-real-token') $$, '42501', 'INVALID_LINK', 'A wrong link is refused');
select is(public.donor_portal(current_setting('tests.token')) ->> 'phone_masked', '010*****101', 'Donor sees only a masked number');
select is((public.donor_portal(current_setting('tests.token')) ->> 'shared_last_30_days')::integer, 1,
  'Donor sees how many students received the number');
select lives_ok($$ select public.donor_portal_report_misuse(current_setting('tests.token'), 'call from 01799999999 at night') $$,
  'Donor can report misuse');
select ok(public.donor_portal_pause(current_setting('tests.token'), 7) ->> 'paused_until' is not null, 'Donor pauses for a week');
select is(public.donor_portal_withdraw(current_setting('tests.token')) ->> 'withdrawn', 'true', 'Donor withdraws consent');
reset role;
select is((select count(*)::integer from private.donor_contacts where donor_id = tests.donor('D1')), 0, 'Withdrawal deletes the number');
select is(private.add_donor('Again', 'B+', '01000000101', null, array['mirpur'], null, true, true, 'import'), null,
  'A withdrawn number cannot be re-imported');
select ok((select note from private.review_items where kind = 'abuse_report' limit 1) !~ '[0-9]{10}',
  'Numbers in a misuse report are removed');

-- ---------------------------------------------------------------------------
-- UIU student email domains (fictional local parts)
-- ---------------------------------------------------------------------------
select ok(bool_and(private.is_student_email('test2620001@' || d)), 'All 11 UIU program subdomains are accepted')
from unnest(array['bscse.uiu.ac.bd', 'bba.uiu.ac.bd', 'bba-ais.uiu.ac.bd', 'bseee.uiu.ac.bd', 'bsce.uiu.ac.bd',
  'bsds.uiu.ac.bd', 'bsbge.uiu.ac.bd', 'bpharm.uiu.ac.bd', 'bseco.uiu.ac.bd', 'bsseds.uiu.ac.bd', 'baeng.uiu.ac.bd']) d;
select ok(private.is_student_email('  Test2620001@BSCSE.UIU.AC.BD  '), 'Case and outer spaces do not matter');
select ok(not bool_or(private.is_student_email(e)), 'Gmail, staff and mistyped domains are not student emails')
from unnest(array['test2620001@gmail.com', 'staff@uiu.ac.bd', 'test2620001@uiu.ac.bd', 'test2620001@bscse.uiu.edu.bd',
  'test2620001@bscse.uiu.ac', 'test2620001@gmail.uiu.ac.bd', 'test2620001@x.bscse.uiu.ac.bd', '@bscse.uiu.ac.bd',
  'test2620001bscse.uiu.ac.bd', 'test2620001@bscse.uiu.ac.bd@gmail.com']) e;
select is((select count(*)::integer from private.student_email_domains where domain = 'student.uiu.ac.bd'), 0,
  'The old placeholder domain is gone');
set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-00000000000d');
select is(public.my_status() ->> 'student_email', 'false', 'my_status tells a Gmail sign-in it is not a student email');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select is(public.my_status() ->> 'student_email', 'true', 'my_status accepts a UIU program email');
reset role;

-- ---------------------------------------------------------------------------
-- Self-service switch
-- ---------------------------------------------------------------------------
update private.settings set value = 'false' where key = 'blood_self_service_open';
set local role anon;
select is(public.blood_service_open(), false, 'Anyone can see that self-service is closed');
reset role;
set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-000000000011');
select throws_ok($$ select public.verify_student_by_email('Test Person', '0112620099', '01000000999') $$,
  '42501', 'SERVICE_CLOSED', 'Closed: no new verification');
select tests.as_user('a0000000-0000-4000-8000-00000000000a');
select throws_ok($$ select public.create_blood_request('B+', 'whole_blood', 1, tests.hospital('Example Hospital 1'), '2026-12-02 16:00+06', 'surgery', 'family') $$,
  '42501', 'SERVICE_CLOSED', 'Closed: no new request');
select throws_ok($$ select public.reveal_donor_contact(gen_random_uuid(), gen_random_uuid()) $$,
  '42501', 'SERVICE_CLOSED', 'Closed: no number is revealed');
reset role;
select is((select count(*)::integer from information_schema.routine_privileges
  where routine_schema = 'private' and routine_name like '%\_impl' and grantee in ('anon', 'authenticated', 'PUBLIC')), 0,
  'The real functions behind the switch are not callable from the API');
update private.settings set value = 'true' where key = 'blood_self_service_open';
set local role anon;
select is(public.blood_service_open(), true, 'Open again after one update');
reset role;

-- ---------------------------------------------------------------------------
-- Phase 1: request details, search steps, two-report rule, self-registration, reviews
-- AB- at Example Hospital 3 (Shahbag). Shahbag's neighbours are Dhanmondi and Mohakhali.
-- ---------------------------------------------------------------------------
select tests.at('2026-12-20 10:00:00+06');
select private.add_donor('P1', 'AB-', '01000009301', null, array['shahbag'], null, true, true, 'fictional_seed');
select private.add_donor('P2', 'AB-', '01000009302', null, array['dhanmondi'], null, true, true, 'fictional_seed');
select private.add_donor('P3', 'AB-', '01000009303', null, array['uttara'], null, true, true, 'fictional_seed');
select tests.add_user('a0000000-0000-4000-8000-000000000031', 'p1@bscse.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000032', 'q1@bba.uiu.ac.bd');
select tests.add_user('a0000000-0000-4000-8000-000000000033', 'selfie@gmail.com');

set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-000000000031');
select public.verify_student_by_email('Student P', '2021000031', '01000000031');
select throws_ok($$ select public.create_blood_request('AB-', 'whole_blood', 1, tests.hospital('Example Hospital 3'), '2026-12-20 18:00+06', null, null) $$,
  '22023', 'REQUEST_DETAILS_REQUIRED', 'A request needs the reason and relation to the patient');
select throws_ok($$ select public.create_blood_request('AB-', 'whole_blood', 1, tests.hospital('Example Hospital 3'), '2026-12-20 18:00+06', 'surgery', 'family', '12345') $$,
  '22023', 'INVALID_PHONE', 'A wrong attendant phone is rejected');
select is(public.create_blood_request('AB-', 'whole_blood', 1, tests.hospital('Example Hospital 3'), '2026-12-20 18:00+06',
          'surgery', 'family', '01000009777', 'Ward 5') -> 'search' ->> 'level', 'hospital', 'Search starts in the hospital area');
select is(tests.card_donors('a0000000-0000-4000-8000-000000000031'), 'P1', 'Only the Shahbag donor is offered first');
select ok(position('+880' in public.get_my_request(null)::text) = 0, 'The student''s view holds no phone, not even the attendant''s');
select is((public.get_my_request(null) -> 'search' ->> 'can_expand')::boolean, false, 'Cannot widen while a donor is still free');
select throws_ok($$ select public.expand_search(tests.req_of('a0000000-0000-4000-8000-000000000031')) $$,
  'P0001', 'DONORS_STILL_AVAILABLE', 'Widening is refused while cards are unused');
select throws_ok($$ select public.add_nearby_area(tests.req_of('a0000000-0000-4000-8000-000000000031'), 'dhanmondi') $$,
  'P0001', 'DONORS_STILL_AVAILABLE', 'Single nearby areas follow the same rule');

select public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000031'), tests.card('a0000000-0000-4000-8000-000000000031', 'P1'));
select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-000000000031', 'P1'), 'not_today');
select is((public.get_my_request(null) -> 'search' ->> 'can_expand')::boolean, true, 'After the last free donor says no, widening opens');
select is(public.expand_search(tests.req_of('a0000000-0000-4000-8000-000000000031')) -> 'search' ->> 'level', 'nearby', 'Step 2: nearby areas');
select is(tests.card_donors('a0000000-0000-4000-8000-000000000031'), 'P1,P2', 'The Dhanmondi donor appears, Uttara does not');

select public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000031'), tests.card('a0000000-0000-4000-8000-000000000031', 'P2'));
select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-000000000031', 'P2'), 'wrong_number');
reset role;
select is((select phone_status from private.donor_contacts where donor_id = tests.donor('P2')), 'ok',
  'One "wrong number" report does not hide an imported donor');
select ok((select low_priority_until > private.now() from private.donors where id = tests.donor('P2')), '…but moves them to the back');
select is((select count(*)::integer from private.review_items where donor_id = tests.donor('P2') and kind = 'wrong_number' and status = 'open'), 1,
  '…and opens a review');
set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-000000000031');
select is(public.expand_search(tests.req_of('a0000000-0000-4000-8000-000000000031')) -> 'search' ->> 'level', 'city', 'Step 3: all of Dhaka');
select ok(position('P3' in tests.card_donors('a0000000-0000-4000-8000-000000000031')) > 0, 'The Uttara donor appears city-wide');
select throws_ok($$ select public.expand_search(tests.req_of('a0000000-0000-4000-8000-000000000031')) $$,
  'P0001', 'ALREADY_CITY_WIDE', 'There is no step after the whole city');

-- Coordinator sees the request details, including the attendant's phone.
select tests.as_user('a0000000-0000-4000-8000-00000000000e');
select is(public.coord_request_timeline(tests.req_of('a0000000-0000-4000-8000-000000000031')) -> 'details' ->> 'attendant_phone',
  '+8801000009777', 'Coordinator sees the attendant''s phone');
select is(public.coord_request_timeline(tests.req_of('a0000000-0000-4000-8000-000000000031')) -> 'details' ->> 'reason',
  'surgery', 'Coordinator sees why blood is needed');

-- Self-registration
select tests.as_user('a0000000-0000-4000-8000-000000000033');
select throws_ok($$ select public.register_as_donor('Selfie', 'AB-', '01000009888', array['uttara'], null, false) $$,
  '22023', 'CONSENT_REQUIRED', 'Registering needs explicit consent');
select throws_ok($$ select public.register_as_donor('Selfie', 'AB-', '01000009888', '{}', null, true) $$,
  '22023', 'AREAS_REQUIRED', 'Registering needs at least one area');
select throws_ok($$ select public.register_as_donor('Selfie', 'AB-', '01000009301', array['uttara'], null, true) $$,
  '23505', 'DUPLICATE_PHONE', 'A number already on the list cannot be registered again');
select is(public.register_as_donor('Selfie', 'AB-', '01000009888', array['uttara'], null, true) ->> 'existing', 'false',
  'A donor can register themselves');
select is(public.register_as_donor('Other', 'O+', '01000009889', array['badda'], null, true) ->> 'existing', 'true',
  'One account registers one donor; a second try returns the same donor');
select is(public.my_donor_link() ->> 'registered', 'true', 'The donor can get their personal link again');
select ok(public.donor_portal(public.my_donor_link() ->> 'token') ->> 'first_name' = 'Selfie', 'The link opens the donor page');

-- A second student reports P2 as a wrong number: now hidden. The unreached self-registered number is hidden on the first report.
select tests.as_user('a0000000-0000-4000-8000-000000000032');
select public.verify_student_by_email('Student Q', '2021000032', '01000000032');
select public.create_blood_request('AB-', 'whole_blood', 1, tests.hospital('Example Hospital 3'), '2026-12-20 19:00+06', 'accident', 'friend');
select public.expand_search(tests.req_of('a0000000-0000-4000-8000-000000000032'));
select public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000032'), tests.card('a0000000-0000-4000-8000-000000000032', 'P2'));
select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-000000000032', 'P2'), 'wrong_number');
select public.expand_search(tests.req_of('a0000000-0000-4000-8000-000000000032'));
select public.reveal_donor_contact(tests.req_of('a0000000-0000-4000-8000-000000000032'), tests.card('a0000000-0000-4000-8000-000000000032', 'Selfie'));
select public.report_contact_outcome(tests.reveal_of('a0000000-0000-4000-8000-000000000032', 'Selfie'), 'wrong_number');
reset role;
select is((select phone_status from private.donor_contacts where donor_id = tests.donor('P2')), 'reported_wrong',
  'Two different students reporting "wrong number" hide the number');
select is((select phone_status from private.donor_contacts where donor_id = tests.donor('Selfie')), 'reported_wrong',
  'An unreached self-registered number is hidden on the first report');

-- Reviews: a coordinator checks P2 and restores them.
create function tests.review_id(p_name text) returns uuid language sql security definer as $$
  select id from private.review_items where donor_id = tests.donor(p_name) and status = 'open' and kind = 'wrong_number'
$$;
grant execute on function tests.review_id(text) to authenticated;
set local role authenticated;
select tests.as_user('a0000000-0000-4000-8000-000000000031');
select throws_ok($$ select public.coord_resolve_review(gen_random_uuid(), 'dismiss') $$, '42501', 'NOT_AUTHORIZED',
  'Students cannot close review items');
select tests.as_user('a0000000-0000-4000-8000-00000000000e');
select ok(public.coord_review_contact(tests.review_id('P2')) ->> 'phone' is not null,
  'Coordinator can see a reported donor''s number to check it');
select lives_ok($$ select public.coord_resolve_review(tests.review_id('P2'), 'confirm_ok', 'Called, number is right') $$,
  'Coordinator confirms the donor is fine');
reset role;
select is((select phone_status from private.donor_contacts where donor_id = tests.donor('P2')), 'ok', 'P2 is back on the list');
select is((select count(*)::integer from private.review_items where donor_id = tests.donor('P2') and status = 'open' and kind = 'wrong_number'), 0,
  'The review item is closed');

select * from finish();
rollback;
