-- Phase 3A.1: classify verified UIU students without creating a second identity table.
-- Club identity remains auth.users -> volunteer_profiles; non-member students remain
-- represented by their verified auth user and registration application only.

alter table public.membership_applications
  drop constraint if exists membership_applications_registration_type_check;

alter table public.membership_applications
  add constraint membership_applications_registration_type_check
  check (registration_type is null or registration_type in ('ui_student', 'general_member', 'panel_member'));

create or replace function public.capture_uiussc_registration()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_email text := lower(btrim(coalesce(new.email, '')));
  v_phone text := regexp_replace(coalesce(v_meta ->> 'phone', ''), '[^0-9+]', '', 'g');
  v_student_id text := upper(regexp_replace(btrim(coalesce(v_meta ->> 'student_id', '')), '\s+', '', 'g'));
  v_registration_type text := v_meta ->> 'registration_type';
  v_prior_membership_status text := v_meta ->> 'prior_membership_status';
  v_position_id uuid;
  v_department_id uuid;
begin
  if v_meta ->> 'uiussc_registration_version' is distinct from '1' then
    return new;
  end if;

  if not public.is_registration_email_allowed(v_email) then
    raise exception 'Official UIU email required' using errcode = '22023';
  end if;

  if nullif(btrim(v_meta ->> 'full_name'), '') is null
    or nullif(v_student_id, '') is null
    or nullif(btrim(v_meta ->> 'academic_department'), '') is null
    or nullif(btrim(v_meta ->> 'program'), '') is null
    or nullif(btrim(v_meta ->> 'batch'), '') is null then
    raise exception 'Missing required registration fields' using errcode = '22023';
  end if;

  if v_phone !~ '^\+8801[3-9][0-9]{8}$' then
    raise exception 'Invalid Bangladesh phone number' using errcode = '22023';
  end if;

  if v_registration_type not in ('ui_student', 'general_member', 'panel_member') then
    raise exception 'Invalid registration type' using errcode = '22023';
  end if;

  if v_prior_membership_status not in ('existing_club_member', 'not_club_member') then
    raise exception 'Invalid prior membership status' using errcode = '22023';
  end if;

  if v_registration_type = 'ui_student' and v_prior_membership_status <> 'not_club_member' then
    raise exception 'UIU Student account must be a non-club-member registration' using errcode = '22023';
  end if;

  if v_registration_type in ('general_member', 'panel_member')
    and v_prior_membership_status <> 'existing_club_member' then
    raise exception 'Club member registration must confirm existing membership' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.volunteer_profiles profile
    where profile.email_normalized = v_email
       or profile.student_id_normalized = lower(v_student_id)
  ) then
    raise exception 'Email or Student ID is already registered' using errcode = '23505';
  end if;

  if v_registration_type = 'panel_member' then
    begin
      v_position_id := nullif(v_meta ->> 'requested_position_id', '')::uuid;
      v_department_id := nullif(v_meta ->> 'requested_department_id', '')::uuid;
    exception when invalid_text_representation then
      raise exception 'Invalid requested position or department' using errcode = '22023';
    end;

    if v_position_id is null or not exists (
      select 1 from public.club_positions position
      where position.id = v_position_id
        and position.panel_registration_enabled = true
        and position.status = 'active'
        and position.archived_at is null
    ) then
      raise exception 'Active requested position required' using errcode = '22023';
    end if;
  end if;

  insert into public.membership_applications (
    full_name, student_id, department, trimester, email, phone, blood_group,
    interested_department, skills, motivation, status, auth_user_id,
    registration_type, prior_membership_status, program, batch,
    requested_position_id, requested_department_id
  )
  values (
    btrim(v_meta ->> 'full_name'), v_student_id,
    btrim(v_meta ->> 'academic_department'), null, v_email, v_phone,
    null, null, null, null, 'pending_verification', new.id,
    v_registration_type, v_prior_membership_status,
    btrim(v_meta ->> 'program'), btrim(v_meta ->> 'batch'),
    v_position_id, v_department_id
  );

  return new;
end;
$$;

create or replace function public.enforce_panel_registration_request()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  v_position public.club_positions%rowtype;
begin
  if new.registration_type is null then return new; end if;

  if new.registration_type in ('ui_student', 'general_member') then
    if new.requested_position_id is not null or new.requested_department_id is not null then
      raise exception 'Non-panel registration cannot request panel access' using errcode = '22023';
    end if;
    return new;
  end if;

  if new.registration_type <> 'panel_member' then
    raise exception 'Invalid registration type' using errcode = '22023';
  end if;

  select position.* into v_position
  from public.club_positions position
  where position.id = new.requested_position_id
    and position.panel_registration_enabled = true
    and position.status = 'active'
    and position.archived_at is null;

  if not found then
    raise exception 'Requested position is not available for Panel Member registration' using errcode = '22023';
  end if;

  if v_position.registration_department_id is distinct from new.requested_department_id then
    raise exception 'Requested department is not authorized for this position' using errcode = '22023';
  end if;

  if v_position.registration_department_id is not null and not exists (
    select 1 from public.club_departments department
    where department.id = v_position.registration_department_id
      and department.status = 'active'
      and department.archived_at is null
  ) then
    raise exception 'Requested department is not active' using errcode = '22023';
  end if;

  return new;
end;
$$;

alter function public.finalize_uiussc_registration(text)
rename to finalize_uiussc_club_registration;

revoke all on function public.finalize_uiussc_club_registration(text) from anon, authenticated, public;

create or replace function public.finalize_uiussc_registration(p_profile_photo_url text default null)
returns table(profile_id uuid, application_status text, member_category text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_auth_user auth.users%rowtype;
  v_application public.membership_applications%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select * into v_auth_user from auth.users where id = auth.uid();

  if not found or v_auth_user.email_confirmed_at is null then
    raise exception 'Email verification required' using errcode = '42501';
  end if;

  if v_auth_user.phone_confirmed_at is null or nullif(btrim(coalesce(v_auth_user.phone, '')), '') is null then
    raise exception 'Phone verification required' using errcode = '42501';
  end if;

  if not public.is_registration_email_allowed(v_auth_user.email) then
    raise exception 'Official UIU email required' using errcode = '42501';
  end if;

  select * into v_application
  from public.membership_applications application
  where application.auth_user_id = auth.uid()
    and application.registration_type is not null
  order by application.submitted_at desc
  limit 1
  for update;

  if not found then
    raise exception 'Registration application not found' using errcode = 'P0002';
  end if;

  if v_application.registration_type <> 'ui_student' then
    return query
    select * from public.finalize_uiussc_club_registration(p_profile_photo_url);
    return;
  end if;

  if v_application.status not in ('pending_verification', 'approved') then
    raise exception 'Student registration is not eligible for finalization' using errcode = '22023';
  end if;

  if lower(btrim(v_auth_user.email)) <> lower(btrim(v_application.email))
    or regexp_replace(coalesce(v_auth_user.phone, ''), '[^0-9+]', '', 'g')
      <> regexp_replace(coalesce(v_application.phone, ''), '[^0-9+]', '', 'g') then
    raise exception 'Verified contact details do not match registration' using errcode = '42501';
  end if;

  if v_application.prior_membership_status <> 'not_club_member'
    or v_application.requested_position_id is not null
    or v_application.requested_department_id is not null then
    raise exception 'Invalid UIU Student account classification' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.volunteer_profiles profile
    where profile.auth_user_id = auth.uid()
       or profile.email_normalized = lower(btrim(v_application.email))
       or profile.student_id_normalized = lower(regexp_replace(btrim(v_application.student_id), '\s+', '', 'g'))
  ) then
    raise exception 'Club member profile already exists for this identity' using errcode = '23505';
  end if;

  if p_profile_photo_url is not null then
    raise exception 'Profile pictures are available after club membership activation' using errcode = '22023';
  end if;

  update public.membership_applications
  set email_verified_at = v_auth_user.email_confirmed_at,
      phone_verified_at = v_auth_user.phone_confirmed_at,
      status = 'approved',
      reviewed_at = coalesce(reviewed_at, now())
  where id = v_application.id;

  if v_application.status is distinct from 'approved' then
    insert into public.membership_application_status_history (
      membership_application_id, previous_status, new_status, changed_by, reason
    ) values (
      v_application.id, v_application.status, 'approved', null,
      'Official UIU email and phone verified; non-club student account activated'
    );
  end if;

  perform public.write_club_audit_log(
    'registration.ui_student_activated',
    'membership_application',
    v_application.id,
    null,
    jsonb_build_object(
      'registration_type', 'ui_student',
      'prior_membership_status', v_application.prior_membership_status,
      'verification', 'email_and_phone',
      'volunteer_profile_created', false
    )
  );

  return query select null::uuid, 'approved'::text, 'ui_student'::text;
end;
$$;

revoke all on function public.finalize_uiussc_registration(text) from anon, public;
grant execute on function public.finalize_uiussc_registration(text) to authenticated;

create or replace function public.submit_volunteer_onboarding(
  p_full_name text,
  p_student_id text,
  p_email text,
  p_phone text,
  p_academic_department text,
  p_trimester text,
  p_blood_group text,
  p_preferred_department_id uuid
)
returns table (
  volunteer_profile_id uuid,
  department_membership_id uuid,
  onboarding_status text,
  membership_status text
)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_auth_user auth.users%rowtype;
  v_profile public.volunteer_profiles%rowtype;
  v_membership public.volunteer_department_memberships%rowtype;
  v_existing_same_department uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select * into v_auth_user from auth.users where id = auth.uid();

  if not found
    or v_auth_user.email_confirmed_at is null
    or v_auth_user.phone_confirmed_at is null then
    raise exception 'Verified email and phone are required' using errcode = '42501';
  end if;

  if lower(btrim(v_auth_user.email)) <> lower(btrim(p_email))
    or not public.is_registration_email_allowed(v_auth_user.email) then
    raise exception 'Verified official UIU email required' using errcode = '42501';
  end if;

  if exists (
    select 1 from public.membership_applications application
    where application.auth_user_id = auth.uid()
      and application.registration_type is not null
  ) then
    raise exception 'Complete the registered account journey instead of legacy onboarding' using errcode = '42501';
  end if;

  if p_preferred_department_id is not null and not exists (
    select 1 from public.club_departments
    where id = p_preferred_department_id and status = 'active' and archived_at is null
  ) then
    raise exception 'Invalid department' using errcode = '22023';
  end if;

  select * into v_profile
  from public.volunteer_profiles
  where auth_user_id = auth.uid()
  for update;

  if found then
    if v_profile.account_status in ('suspended', 'archived') then
      raise exception 'Profile is not eligible for onboarding update' using errcode = '42501';
    end if;

    update public.volunteer_profiles
    set full_name = btrim(p_full_name),
        student_id = nullif(btrim(p_student_id), ''),
        email = lower(btrim(p_email)),
        phone = nullif(btrim(p_phone), ''),
        academic_department = nullif(btrim(p_academic_department), ''),
        trimester = nullif(btrim(p_trimester), ''),
        blood_group = nullif(btrim(p_blood_group), ''),
        onboarding_status = 'submitted'
    where id = v_profile.id
    returning * into v_profile;
  else
    insert into public.volunteer_profiles (
      auth_user_id, full_name, student_id, email, phone, academic_department,
      trimester, blood_group, account_status, onboarding_status
    ) values (
      auth.uid(), btrim(p_full_name), nullif(btrim(p_student_id), ''),
      lower(btrim(p_email)), nullif(btrim(p_phone), ''),
      nullif(btrim(p_academic_department), ''), nullif(btrim(p_trimester), ''),
      nullif(btrim(p_blood_group), ''), 'pending', 'submitted'
    ) returning * into v_profile;
  end if;

  if p_preferred_department_id is null then
    return query select v_profile.id, null::uuid, v_profile.onboarding_status, null::text;
    return;
  end if;

  select id into v_existing_same_department
  from public.volunteer_department_memberships
  where volunteer_profile_id = v_profile.id
    and department_id = p_preferred_department_id
  for update;

  if v_existing_same_department is not null then
    update public.volunteer_department_memberships
    set membership_status = case when membership_status in ('rejected', 'removed') then 'requested' else membership_status end,
        department_role = 'executive',
        requested_at = coalesce(requested_at, now()),
        rejection_reason = null,
        removed_at = null,
        removed_by = null,
        removal_reason = null
    where id = v_existing_same_department
    returning * into v_membership;
  else
    insert into public.volunteer_department_memberships (
      volunteer_profile_id, department_id, department_role, membership_status, is_primary, requested_at
    ) values (
      v_profile.id, p_preferred_department_id, 'executive', 'requested',
      not exists (select 1 from public.volunteer_department_memberships where volunteer_profile_id = v_profile.id),
      now()
    ) returning * into v_membership;
  end if;

  return query select v_profile.id, v_membership.id, v_profile.onboarding_status, v_membership.membership_status;
end;
$$;

revoke all on function public.submit_volunteer_onboarding(text, text, text, text, text, text, text, uuid) from anon, public;
grant execute on function public.submit_volunteer_onboarding(text, text, text, text, text, text, text, uuid) to authenticated;

create or replace function public.get_my_member_attendance_history(p_limit integer default 20)
returns table(
  record_id uuid,
  activity_name text,
  activity_date date,
  attendance_type text,
  attendance_status text,
  remarks text
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select * from (
    select
      record.id as record_id,
      event.title as activity_name,
      event.event_date as activity_date,
      event.event_kind as attendance_type,
      record.attendance_status,
      record.remarks
    from public.volunteer_attendance_records record
    join public.volunteer_department_attendance_events event on event.id = record.attendance_event_id
    where record.volunteer_profile_id = public.current_volunteer_profile_id()

    union all

    select
      attendance.id,
      event.name,
      event.event_date,
      attendance.attendance_type,
      case when attendance.present is true then 'present'
           when attendance.present is false then 'absent'
           else 'unmarked' end,
      attendance.remarks
    from public.volunteer_attendance attendance
    join public.volunteer_events event on event.id = attendance.event_id
    where attendance.member_id = public.current_volunteer_profile_id()
  ) history
  order by activity_date desc, activity_name
  limit greatest(1, least(coalesce(p_limit, 20), 100));
$$;

create or replace function public.get_my_member_participation_history(p_limit integer default 20)
returns table(
  registration_id uuid,
  event_id uuid,
  event_title text,
  event_slug text,
  event_date date,
  registration_status text,
  registered_at timestamptz
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select
    registration.id,
    event.id,
    event.title,
    event.slug,
    event.event_date,
    registration.status,
    registration.registered_at
  from public.event_registrations registration
  join public.events event on event.id = registration.event_id
  join public.volunteer_profiles profile on profile.id = public.current_volunteer_profile_id()
  where lower(btrim(registration.email)) = profile.email_normalized
     or (
       profile.student_id_normalized is not null
       and lower(regexp_replace(btrim(coalesce(registration.student_id, '')), '\s+', '', 'g')) = profile.student_id_normalized
     )
  order by event.event_date desc, registration.registered_at desc
  limit greatest(1, least(coalesce(p_limit, 20), 100));
$$;

revoke all on function public.get_my_member_attendance_history(integer) from anon, public;
revoke all on function public.get_my_member_participation_history(integer) from anon, public;
grant execute on function public.get_my_member_attendance_history(integer) to authenticated;
grant execute on function public.get_my_member_participation_history(integer) to authenticated;

select public.write_club_audit_log(
  'account_state.uiu_student_classification_ready',
  'registration_email_domain',
  null,
  null,
  jsonb_build_object(
    'phase', '3A.1',
    'account_types', jsonb_build_array('ui_student', 'general_member', 'panel_member'),
    'external_accounts_allowed', false
  )
);
