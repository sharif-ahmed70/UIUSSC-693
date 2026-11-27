-- Phase 3B verified intake acceptance. All fixtures and setting changes are rolled back.

begin;

do $$
declare
  v_auth_user uuid := gen_random_uuid();
  v_suffix text := replace(gen_random_uuid()::text, '-', '');
begin
  perform set_config('phase3b.auth_user', v_auth_user::text, true);
  perform set_config('phase3b.event_title', 'Phase 3B Event ' || v_suffix, true);
  perform set_config('phase3b.notice_title', 'Phase 3B Notice ' || v_suffix, true);

  update public.blood_support_settings
  set setting_value = 'true'::jsonb,
      is_active = true
  where setting_key = 'public_request_intake_enabled';

  insert into public.events (
    title, slug, summary, description, category, event_date, location, status, published_at
  ) values (
    current_setting('phase3b.event_title'), 'phase3b-' || v_suffix,
    'Published event fixture', 'Published event fixture', 'Other', current_date + 7,
    'UIU Campus', 'published', now()
  );

  insert into public.notices (
    title, slug, excerpt, content, category, status, published_at
  ) values (
    current_setting('phase3b.notice_title'), 'phase3b-' || v_suffix,
    'Published notice fixture', 'Published notice fixture', 'General', 'published', now()
  );

  insert into auth.users (
    id, aud, role, email, phone, email_confirmed_at, phone_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at
  ) values (
    v_auth_user, 'authenticated', 'authenticated',
    'phase3b-' || v_suffix || '@student.uiu.ac.bd', '+8801710000201', now(), now(), '{}'::jsonb,
    jsonb_build_object(
      'uiussc_registration_version', '1',
      'full_name', 'Phase 3B UIU Student',
      'phone', '+8801710000201',
      'student_id', 'PHASE3B-' || upper(substr(v_suffix, 1, 10)),
      'academic_department', 'Computer Science and Engineering',
      'program', 'BSc in CSE',
      'batch', '261',
      'registration_type', 'ui_student',
      'prior_membership_status', 'not_club_member',
      'requested_position_id', '',
      'requested_department_id', ''
    ), now(), now()
  );

  perform set_config('request.jwt.claim.sub', v_auth_user::text, true);
  perform set_config('request.jwt.claim.email', 'phase3b-' || v_suffix || '@student.uiu.ac.bd', true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', v_auth_user::text,
    'email', 'phase3b-' || v_suffix || '@student.uiu.ac.bd',
    'role', 'authenticated'
  )::text, true);

  perform public.finalize_uiussc_registration(null);
end;
$$;

do $$
begin
  if has_function_privilege(
    'anon',
    'public.submit_public_blood_request(text,text,text,text,integer,timestamptz,text,text,text,text,text,text)',
    'EXECUTE'
  ) then
    raise exception 'Anonymous role can execute verified blood intake';
  end if;

  if not has_function_privilege(
    'authenticated',
    'public.submit_public_blood_request(text,text,text,text,integer,timestamptz,text,text,text,text,text,text)',
    'EXECUTE'
  ) then
    raise exception 'Authenticated role cannot execute verified blood intake';
  end if;

  if has_table_privilege('authenticated', 'public.blood_donor_contacts', 'SELECT')
    or has_table_privilege('authenticated', 'public.blood_request_contacts', 'SELECT') then
    raise exception 'Authenticated clients have direct Blood Support contact access';
  end if;
end;
$$;

set local role authenticated;

do $$
declare
  v_request_id uuid;
  v_duplicate_blocked boolean := false;
  v_count integer;
begin
  if public.can_view_blood_operations()
    or public.can_manage_blood_requests()
    or public.can_manage_blood_donors()
    or public.can_manage_blood_matches() then
    raise exception 'UIU Student received Blood Support operational capability';
  end if;

  select count(*) into v_count
  from public.events
  where title = current_setting('phase3b.event_title') and status = 'published';
  if v_count <> 1 then
    raise exception 'UIU Student cannot read published events';
  end if;

  select count(*) into v_count
  from public.notices
  where title = current_setting('phase3b.notice_title') and status = 'published';
  if v_count <> 1 then
    raise exception 'UIU Student cannot read published notices';
  end if;

  select result.blood_request_id into v_request_id
  from public.submit_public_blood_request(
    'Untrusted Name', '0000000', 'attacker@example.com', 'A+', 2,
    now() + interval '1 day', 'UIU Medical Centre', 'Badda', 'Dhaka',
    'urgent', 'PHASE3B-PATIENT', 'Friend'
  ) result;
  perform set_config('phase3b.request_id', v_request_id::text, true);

  begin
    perform * from public.submit_public_blood_request(
      'Different Name', '1111111', 'other@example.com', 'A+', 2,
      now() + interval '1 day', 'UIU Medical Centre', 'Badda', 'Dhaka',
      'urgent', 'PHASE3B-PATIENT', 'Friend'
    );
  exception when sqlstate 'P0001' then
    v_duplicate_blocked := true;
  end;
  if not v_duplicate_blocked then
    raise exception 'Duplicate blood request was accepted';
  end if;

  select count(*) into v_count from public.blood_requests;
  if v_count <> 0 then
    raise exception 'UIU Student can read operational blood requests';
  end if;

  select count(*) into v_count from public.blood_donor_profiles;
  if v_count <> 0 then
    raise exception 'UIU Student can read donor profiles';
  end if;

  select count(*) into v_count from public.blood_matches;
  if v_count <> 0 then
    raise exception 'UIU Student can read blood matches';
  end if;
end;
$$;

reset role;

do $$
declare
  v_auth_user uuid := current_setting('phase3b.auth_user')::uuid;
  v_request_id uuid := current_setting('phase3b.request_id')::uuid;
  v_email text;
  v_phone text;
begin
  if not exists (
    select 1 from public.blood_requests request
    where request.id = v_request_id
      and request.requester_auth_user_id = v_auth_user
      and request.request_status = 'submitted'
  ) then
    raise exception 'Verified requester Auth identity was not stored';
  end if;

  select contact.email, contact.phone into v_email, v_phone
  from public.blood_request_contacts contact
  where contact.blood_request_id = v_request_id;

  if v_email not like 'phase3b-%@student.uiu.ac.bd' or v_phone <> '+8801710000201' then
    raise exception 'Blood request contact did not use verified Auth identity';
  end if;
end;
$$;

rollback;
