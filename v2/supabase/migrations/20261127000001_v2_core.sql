-- UIUSSC v2 / 001 core
-- Private schema (never exposed through the Data API), tunable settings, a testable clock,
-- staff roles, areas, hospitals, trimesters and one-time UIU student verification.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Settings: every pilot number lives here so the team can tune without code.
-- ---------------------------------------------------------------------------
create table private.settings (
  key text primary key check (key ~ '^[a-z0-9_]+$'),
  value jsonb not null,
  description text not null,
  updated_at timestamptz not null default now()
);

insert into private.settings (key, value, description) values
  ('daily_reveal_cap',                 '5',     'R3: distinct new numbers per requester per rolling 24h'),
  ('daily_reveal_per_extra_unit',      '2',     'R3: extra numbers per additional unit requested'),
  ('daily_reveal_ceiling',             '9',     'R3: hard ceiling for the 24h cap before coordinator grants'),
  ('monthly_reveal_cap',               '12',    'R4: distinct new numbers per requester per rolling 30 days'),
  ('initial_cards',                    '3',     'Cards shown in the first batch'),
  ('hold_minutes',                     '30',    'How long an opened number is held for the requester'),
  ('no_answer_min_seconds',            '60',    'R6: earliest time after opening that "no answer" is accepted'),
  ('no_answer_retry_minutes',          '15',    'Requester may retry the same donor after this'),
  ('no_answer_rest_minutes',           '20',    'Other requesters wait this long after a no-answer'),
  ('callback_max_minutes',             '180',   'Longest hold for "call me later"'),
  ('agreed_hold_hours_after_needed',   '6',     'Agreed donor stays held until needed_at plus this'),
  ('agreed_hold_max_hours',            '48',    'Upper bound for an agreed hold'),
  ('donor_week_requester_cap',         '2',     'R7: distinct requesters who may receive one donor per 7 days'),
  ('contact_pause_days',               '120',   'Contact pause after a donation (not a medical rule)'),
  ('not_today_hours',                  '24',    'Pause after "cannot today"'),
  ('low_priority_no_answer_requests',  '3',     'No-answers on this many requests in 14 days lowers priority'),
  ('coordinator_max_grant',            '3',     'Largest single extra-number grant by a coordinator'),
  ('request_expire_hours_after_needed','12',    'Open requests expire this long after needed_at'),
  ('use_fictional_donors',             'false', 'true only in the fictional-data test project'),
  ('allow_test_phone_prefix',          'false', 'true only in test: accepts +88010XXXXXXXX numbers'),
  ('allow_fake_clock',                 'false', 'true only in automated tests');

create function private.setting_int(p_key text)
returns integer language sql stable set search_path = '' as $$
  select (value #>> '{}')::integer from private.settings where key = p_key
$$;

create function private.setting_bool(p_key text)
returns boolean language sql stable set search_path = '' as $$
  select coalesce((select (value #>> '{}')::boolean from private.settings where key = p_key), false)
$$;

-- Clock that tests can move. API callers cannot set app.fake_now, and it is ignored
-- unless allow_fake_clock is true, which only the test suite sets.
create function private.now()
returns timestamptz language plpgsql stable set search_path = '' as $$
declare
  v text;
begin
  if private.setting_bool('allow_fake_clock') then
    v := current_setting('app.fake_now', true);
    if v is not null and v <> '' then
      return v::timestamptz;
    end if;
  end if;
  return now();
end;
$$;

-- ---------------------------------------------------------------------------
-- Audit trail. Never stores phone numbers, emails or tokens.
-- ---------------------------------------------------------------------------
create table private.audit_events (
  id bigint generated always as identity primary key,
  actor_id uuid,
  action text not null check (action ~ '^[A-Z0-9_]+$'),
  request_id uuid,
  donor_id uuid,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null,
  constraint audit_no_contact_data check (
    not (detail ?| array['phone', 'phone_e164', 'email', 'token'])
    and detail::text !~ '[0-9]{10,}'
  )
);
create index audit_events_request_idx on private.audit_events (request_id, created_at);
create index audit_events_actor_idx on private.audit_events (actor_id, created_at);

create function private.audit(p_action text, p_request uuid, p_donor uuid, p_detail jsonb default '{}'::jsonb)
returns void language sql security definer set search_path = '' as $$
  insert into private.audit_events (actor_id, action, request_id, donor_id, detail, created_at)
  values (auth.uid(), p_action, p_request, p_donor, coalesce(p_detail, '{}'::jsonb), private.now())
$$;

-- ---------------------------------------------------------------------------
-- Staff roles (small, explicit). site_admin implies every role.
-- ---------------------------------------------------------------------------
create table private.user_roles (
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('content_editor', 'blood_coordinator', 'data_admin', 'site_admin')),
  granted_by uuid references auth.users (id) on delete set null,
  granted_at timestamptz not null default now(),
  primary key (user_id, role)
);

create function private.has_role(p_role text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.user_roles
    where user_id = auth.uid() and role in (p_role, 'site_admin')
  )
$$;

-- ---------------------------------------------------------------------------
-- Areas and hospitals (public reference data, read-only through the API).
-- ---------------------------------------------------------------------------
create table public.areas (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  name_bn text not null,
  name_en text not null,
  is_active boolean not null default true
);

create table public.area_neighbors (
  area_id text not null references public.areas (id) on delete cascade,
  neighbor_id text not null references public.areas (id) on delete cascade,
  primary key (area_id, neighbor_id),
  check (area_id <> neighbor_id)
);

create table public.hospitals (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  area_id text not null references public.areas (id),
  is_active boolean not null default true,
  unique (name, area_id)
);

alter table public.areas enable row level security;
alter table public.area_neighbors enable row level security;
alter table public.hospitals enable row level security;
create policy "Anyone can read active areas" on public.areas for select to anon, authenticated using (is_active);
create policy "Anyone can read area neighbors" on public.area_neighbors for select to anon, authenticated using (true);
create policy "Anyone can read active hospitals" on public.hospitals for select to anon, authenticated using (is_active);
revoke insert, update, delete, truncate on public.areas, public.area_neighbors, public.hospitals from anon, authenticated;

-- ---------------------------------------------------------------------------
-- Student verification: UIU student email (primary) or coordinator review.
-- Valid until the end of the current trimester.
-- ---------------------------------------------------------------------------
create table private.student_email_domains (
  domain text primary key check (domain = lower(domain)),
  include_subdomains boolean not null default false,
  is_active boolean not null default true
);

create table private.trimesters (
  id text primary key,
  starts_on date not null,
  ends_on date not null,
  check (ends_on > starts_on)
);

create table private.student_verifications (
  user_id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null check (char_length(btrim(full_name)) between 2 and 120),
  student_id text not null check (student_id ~ '^[0-9]{6,12}$'),
  phone_e164 text not null check (phone_e164 ~ '^\+8801[0-9]{9}$'),
  method text not null check (method in ('uiu_email', 'id_card_review', 'in_person')),
  verified_at timestamptz not null,
  valid_until timestamptz not null,
  reviewed_by uuid references auth.users (id) on delete set null,
  suspended_until timestamptz,
  suspension_reason text,
  banned_at timestamptz,
  updated_at timestamptz not null
);
create unique index student_verifications_student_id_idx on private.student_verifications (student_id);

create function private.is_student_email(p_email text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.student_email_domains d
    where d.is_active
      and (
        lower(split_part(btrim(coalesce(p_email, '')), '@', 2)) = d.domain
        or (d.include_subdomains and lower(split_part(btrim(coalesce(p_email, '')), '@', 2)) like '%.' || d.domain)
      )
  )
  and position('@' in btrim(coalesce(p_email, ''))) > 1
$$;

create function private.normalize_bd_phone(p_phone text)
returns text language plpgsql stable set search_path = '' as $$
declare
  d text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
begin
  if d ~ '^8801[0-9]{9}$' then
    d := '+' || d;
  elsif d ~ '^01[0-9]{9}$' then
    d := '+88' || d;
  else
    return null;
  end if;
  if d ~ '^\+8801[3-9][0-9]{8}$' then
    return d;
  end if;
  if d ~ '^\+88010[0-9]{8}$' and private.setting_bool('allow_test_phone_prefix') then
    return d;
  end if;
  return null;
end;
$$;

create function private.is_verified(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.student_verifications v
    where v.user_id = p_user
      and v.valid_until > private.now()
      and v.banned_at is null
      and (v.suspended_until is null or v.suspended_until <= private.now())
  )
$$;

create function private.current_trimester_end()
returns timestamptz language sql stable set search_path = '' as $$
  select ((t.ends_on + 1)::timestamp at time zone 'Asia/Dhaka')
  from private.trimesters t
  where (private.now() at time zone 'Asia/Dhaka')::date between t.starts_on and t.ends_on
  order by t.ends_on desc
  limit 1
$$;

create function private.upsert_verification(
  p_user uuid, p_full_name text, p_student_id text, p_phone text, p_method text, p_reviewer uuid
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_phone text := private.normalize_bd_phone(p_phone);
  v_until timestamptz := private.current_trimester_end();
  v_sid text := btrim(coalesce(p_student_id, ''));
begin
  if v_phone is null then
    raise exception 'INVALID_PHONE' using errcode = '22023';
  end if;
  if v_until is null then
    raise exception 'TRIMESTER_NOT_CONFIGURED' using errcode = 'P0001';
  end if;
  if exists (select 1 from private.student_verifications where student_id = v_sid and user_id <> p_user) then
    raise exception 'STUDENT_ID_IN_USE' using errcode = 'P0001',
      hint = 'Another account already uses this student ID. A coordinator must resolve it.';
  end if;

  insert into private.student_verifications as sv
    (user_id, full_name, student_id, phone_e164, method, verified_at, valid_until, reviewed_by, updated_at)
  values (p_user, btrim(p_full_name), v_sid, v_phone, p_method, private.now(), v_until, p_reviewer, private.now())
  on conflict (user_id) do update set
    full_name = excluded.full_name,
    student_id = excluded.student_id,
    phone_e164 = excluded.phone_e164,
    method = excluded.method,
    verified_at = excluded.verified_at,
    valid_until = excluded.valid_until,
    reviewed_by = excluded.reviewed_by,
    updated_at = excluded.updated_at;
  -- suspensions and bans are intentionally preserved on re-verification

  perform private.audit('STUDENT_VERIFIED', null, null, jsonb_build_object('method', p_method));
  return jsonb_build_object('verified', true, 'valid_until', v_until);
end;
$$;

-- Called after the student signs in with an emailed one-time code.
create function public.verify_student_by_email(p_full_name text, p_student_id text, p_phone text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_confirmed timestamptz;
begin
  if v_uid is null then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  select u.email, u.email_confirmed_at into v_email, v_confirmed from auth.users u where u.id = v_uid;
  if v_confirmed is null or not private.is_student_email(v_email) then
    raise exception 'UIU_STUDENT_EMAIL_REQUIRED' using errcode = '42501';
  end if;
  return private.upsert_verification(v_uid, p_full_name, p_student_id, p_phone, 'uiu_email', null);
end;
$$;

-- Fallback after a coordinator checks an ID card and current registration slip.
create function public.coord_verify_student(
  p_user_id uuid, p_full_name text, p_student_id text, p_phone text, p_method text
) returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if not private.has_role('blood_coordinator') then
    raise exception 'NOT_AUTHORIZED' using errcode = '42501';
  end if;
  if p_method not in ('id_card_review', 'in_person') then
    raise exception 'INVALID_METHOD' using errcode = '22023';
  end if;
  return private.upsert_verification(p_user_id, p_full_name, p_student_id, p_phone, p_method, auth.uid());
end;
$$;

create function public.my_status()
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'signed_in', auth.uid() is not null,
    'verified', private.is_verified(auth.uid()),
    'valid_until', (select valid_until from private.student_verifications where user_id = auth.uid()),
    'suspended', exists (
      select 1 from private.student_verifications
      where user_id = auth.uid()
        and (banned_at is not null or suspended_until > private.now())
    ),
    'roles', coalesce((select jsonb_agg(role order by role) from private.user_roles where user_id = auth.uid()), '[]'::jsonb)
  )
$$;

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------
revoke all on all tables in schema private from public, anon, authenticated;
revoke all on all functions in schema private from public, anon, authenticated;

revoke execute on function public.verify_student_by_email(text, text, text) from public, anon;
revoke execute on function public.coord_verify_student(uuid, text, text, text, text) from public, anon;
revoke execute on function public.my_status() from public, anon;
grant execute on function public.verify_student_by_email(text, text, text) to authenticated;
grant execute on function public.coord_verify_student(uuid, text, text, text, text) to authenticated;
grant execute on function public.my_status() to authenticated;
