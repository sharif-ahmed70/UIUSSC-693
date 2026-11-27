-- Phase 1: verified UIU registration entry point.
-- Keeps auth.users as authentication identity and volunteer_profiles as business identity.

create table if not exists public.registration_email_domains (
  id uuid primary key default extensions.gen_random_uuid(),
  domain text not null unique,
  domain_type text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  constraint registration_email_domains_domain_check check (
    domain = lower(btrim(domain))
    and domain !~ '@'
    and domain ~ '^[a-z0-9]+([.-][a-z0-9]+)+$'
  ),
  constraint registration_email_domains_type_check check (
    domain_type in ('student', 'institution', 'admin')
  )
);

insert into public.registration_email_domains (domain, domain_type, is_active)
values
  ('student.uiu.ac.bd', 'student', true),
  ('uiu.ac.bd', 'institution', true),
  ('admin.uiu.ac.bd', 'admin', true)
on conflict (domain) do update
set domain_type = excluded.domain_type,
    is_active = true;

alter table public.registration_email_domains enable row level security;

revoke all on table public.registration_email_domains from anon, authenticated;
grant select on table public.registration_email_domains to anon, authenticated;
grant insert, update, delete on table public.registration_email_domains to authenticated;

drop policy if exists "Public can read active registration email domains" on public.registration_email_domains;
create policy "Public can read active registration email domains"
on public.registration_email_domains
for select
to anon, authenticated
using (is_active = true);

drop policy if exists "Super Admin can read all registration email domains" on public.registration_email_domains;
create policy "Super Admin can read all registration email domains"
on public.registration_email_domains
for select
to authenticated
using (public.has_active_platform_role('super_admin'));

drop policy if exists "Super Admin can insert registration email domains" on public.registration_email_domains;
create policy "Super Admin can insert registration email domains"
on public.registration_email_domains
for insert
to authenticated
with check (public.has_active_platform_role('super_admin'));

drop policy if exists "Super Admin can update registration email domains" on public.registration_email_domains;
create policy "Super Admin can update registration email domains"
on public.registration_email_domains
for update
to authenticated
using (public.has_active_platform_role('super_admin'))
with check (public.has_active_platform_role('super_admin'));

drop policy if exists "Super Admin can delete registration email domains" on public.registration_email_domains;
create policy "Super Admin can delete registration email domains"
on public.registration_email_domains
for delete
to authenticated
using (public.has_active_platform_role('super_admin'));

create or replace function public.is_registration_email_allowed(p_email text)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.registration_email_domains allowed
    where allowed.domain = lower(split_part(btrim(coalesce(p_email, '')), '@', 2))
      and allowed.is_active = true
  )
  and position('@' in btrim(coalesce(p_email, ''))) > 1
$$;

revoke all on function public.is_registration_email_allowed(text) from public;
grant execute on function public.is_registration_email_allowed(text) to anon, authenticated;

alter table public.volunteer_profiles
  add column if not exists member_category text,
  add column if not exists program text,
  add column if not exists batch text;

alter table public.volunteer_profiles
  drop constraint if exists volunteer_profiles_member_category_check;

alter table public.volunteer_profiles
  add constraint volunteer_profiles_member_category_check
  check (member_category is null or member_category in ('general_member', 'panel_member'));

grant select (member_category, program, batch) on public.volunteer_profiles to authenticated;

alter table public.membership_applications
  add column if not exists auth_user_id uuid references auth.users(id) on delete restrict,
  add column if not exists volunteer_profile_id uuid references public.volunteer_profiles(id) on delete restrict,
  add column if not exists registration_type text,
  add column if not exists prior_membership_status text,
  add column if not exists program text,
  add column if not exists batch text,
  add column if not exists requested_position_id uuid references public.club_positions(id) on delete restrict,
  add column if not exists requested_department_id uuid references public.club_departments(id) on delete restrict,
  add column if not exists email_verified_at timestamptz,
  add column if not exists phone_verified_at timestamptz;

-- Legacy public applications still provide these values. New verified registrations do not.
alter table public.membership_applications
  alter column trimester drop not null,
  alter column blood_group drop not null,
  alter column interested_department drop not null,
  alter column motivation drop not null;

alter table public.membership_applications
  drop constraint if exists membership_applications_registration_type_check,
  drop constraint if exists membership_applications_prior_membership_status_check,
  drop constraint if exists membership_applications_status_check;

alter table public.membership_applications
  add constraint membership_applications_registration_type_check
    check (registration_type is null or registration_type in ('general_member', 'panel_member')),
  add constraint membership_applications_prior_membership_status_check
    check (prior_membership_status is null or prior_membership_status in ('existing_club_member', 'not_club_member')),
  add constraint membership_applications_status_check
    check (status in (
      'pending', 'pending_verification', 'pending_panel_approval',
      'approved', 'rejected', 'waitlisted', 'withdrawn'
    ));

alter table public.membership_application_status_history
  drop constraint if exists membership_application_status_history_status_check;

alter table public.membership_application_status_history
  add constraint membership_application_status_history_status_check check (
    (
      previous_status is null
      or previous_status in (
        'pending', 'pending_verification', 'pending_panel_approval',
        'approved', 'rejected', 'waitlisted', 'withdrawn'
      )
    )
    and new_status in (
      'pending', 'pending_verification', 'pending_panel_approval',
      'approved', 'rejected', 'waitlisted', 'withdrawn'
    )
  );

create unique index if not exists membership_registration_one_auth_user_idx
on public.membership_applications (auth_user_id)
where auth_user_id is not null
  and registration_type is not null
  and status in ('pending_verification', 'pending_panel_approval', 'approved');

create unique index if not exists membership_registration_one_student_idx
on public.membership_applications (upper(regexp_replace(btrim(student_id), '\s+', '', 'g')))
where registration_type is not null
  and status in ('pending_verification', 'pending_panel_approval', 'approved');

create unique index if not exists membership_registration_one_email_idx
on public.membership_applications (lower(btrim(email)))
where registration_type is not null
  and status in ('pending_verification', 'pending_panel_approval', 'approved');

create index if not exists membership_registration_profile_idx
on public.membership_applications (volunteer_profile_id)
where volunteer_profile_id is not null;

grant select (
  auth_user_id,
  volunteer_profile_id,
  registration_type,
  prior_membership_status,
  program,
  batch,
  requested_position_id,
  requested_department_id,
  email_verified_at,
  phone_verified_at
) on public.membership_applications to authenticated;

drop policy if exists "Authenticated users can read own registration application" on public.membership_applications;
create policy "Authenticated users can read own registration application"
on public.membership_applications
for select
to authenticated
using (auth_user_id = auth.uid());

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

  if v_registration_type not in ('general_member', 'panel_member') then
    raise exception 'Invalid registration type' using errcode = '22023';
  end if;

  if v_prior_membership_status not in ('existing_club_member', 'not_club_member') then
    raise exception 'Invalid prior membership status' using errcode = '22023';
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
        and position.status = 'active'
        and position.archived_at is null
    ) then
      raise exception 'Active requested position required' using errcode = '22023';
    end if;

    if v_department_id is not null and not exists (
      select 1 from public.club_departments department
      where department.id = v_department_id
        and department.status = 'active'
        and department.archived_at is null
    ) then
      raise exception 'Invalid requested department' using errcode = '22023';
    end if;
  end if;

  insert into public.membership_applications (
    full_name,
    student_id,
    department,
    trimester,
    email,
    phone,
    blood_group,
    interested_department,
    skills,
    motivation,
    status,
    auth_user_id,
    registration_type,
    prior_membership_status,
    program,
    batch,
    requested_position_id,
    requested_department_id
  )
  values (
    btrim(v_meta ->> 'full_name'),
    v_student_id,
    btrim(v_meta ->> 'academic_department'),
    null,
    v_email,
    v_phone,
    null,
    null,
    null,
    null,
    'pending_verification',
    new.id,
    v_registration_type,
    v_prior_membership_status,
    btrim(v_meta ->> 'program'),
    btrim(v_meta ->> 'batch'),
    v_position_id,
    v_department_id
  );

  return new;
end;
$$;

revoke all on function public.capture_uiussc_registration() from public, anon, authenticated;

drop trigger if exists capture_uiussc_registration_on_auth_user on auth.users;
create trigger capture_uiussc_registration_on_auth_user
after insert on auth.users
for each row execute function public.capture_uiussc_registration();

create or replace function public.prevent_unimplemented_panel_approval()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if old.registration_type = 'panel_member'
    and old.status = 'pending_panel_approval'
    and new.status is distinct from old.status then
    raise exception 'Panel approval is not available in registration Phase 1' using errcode = '0A000';
  end if;

  return new;
end;
$$;

drop trigger if exists prevent_unimplemented_panel_approval on public.membership_applications;
create trigger prevent_unimplemented_panel_approval
before update on public.membership_applications
for each row execute function public.prevent_unimplemented_panel_approval();

create or replace function public.finalize_uiussc_registration(p_profile_photo_url text default null)
returns table(profile_id uuid, application_status text, member_category text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_auth_user auth.users%rowtype;
  v_application public.membership_applications%rowtype;
  v_profile public.volunteer_profiles%rowtype;
  v_previous_account_status text;
  v_next_status text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select * into v_auth_user
  from auth.users
  where id = auth.uid();

  if not found or v_auth_user.email_confirmed_at is null then
    raise exception 'Email verification required' using errcode = '42501';
  end if;

  if v_auth_user.phone_confirmed_at is null or nullif(btrim(coalesce(v_auth_user.phone, '')), '') is null then
    raise exception 'Phone verification required' using errcode = '42501';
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

  if v_application.status not in ('pending_verification', 'pending_panel_approval', 'approved') then
    raise exception 'Registration is not eligible for finalization' using errcode = '22023';
  end if;

  if lower(btrim(v_auth_user.email)) <> lower(btrim(v_application.email))
    or not public.is_registration_email_allowed(v_auth_user.email) then
    raise exception 'Verified email does not match registration' using errcode = '42501';
  end if;

  if regexp_replace(coalesce(v_auth_user.phone, ''), '[^0-9+]', '', 'g')
    <> regexp_replace(coalesce(v_application.phone, ''), '[^0-9+]', '', 'g') then
    raise exception 'Verified phone does not match registration' using errcode = '42501';
  end if;

  if p_profile_photo_url is not null and (
    p_profile_photo_url !~ '^https://'
    or position('/storage/v1/object/public/profile-photos/' || auth.uid()::text || '/' in p_profile_photo_url) = 0
  ) then
    raise exception 'Invalid profile photo location' using errcode = '22023';
  end if;

  select * into v_profile
  from public.volunteer_profiles profile
  where profile.auth_user_id = auth.uid()
  for update;

  if found then
    if v_profile.account_status in ('suspended', 'archived') or v_profile.archived_at is not null then
      raise exception 'Existing profile is not eligible for registration finalization' using errcode = '42501';
    end if;

    if v_profile.email_normalized is distinct from lower(btrim(v_application.email))
      or v_profile.student_id_normalized is distinct from lower(regexp_replace(btrim(v_application.student_id), '\s+', '', 'g')) then
      raise exception 'Existing profile identity does not match registration' using errcode = '23505';
    end if;

    v_previous_account_status := v_profile.account_status;

    update public.volunteer_profiles
    set full_name = btrim(v_application.full_name),
        email = lower(btrim(v_application.email)),
        phone = v_application.phone,
        student_id = v_application.student_id,
        academic_department = v_application.department,
        program = v_application.program,
        batch = v_application.batch,
        member_category = v_application.registration_type,
        profile_photo_path = coalesce(p_profile_photo_url, profile_photo_path),
        account_status = case when v_application.registration_type = 'general_member' then 'approved' else account_status end,
        onboarding_status = case when v_application.registration_type = 'general_member' then 'approved' else 'submitted' end,
        joined_at = case when v_application.registration_type = 'general_member' then coalesce(joined_at, now()) else joined_at end,
        approved_at = case when v_application.registration_type = 'general_member' then coalesce(approved_at, now()) else approved_at end
    where id = v_profile.id
    returning * into v_profile;
  else
    if exists (
      select 1 from public.volunteer_profiles profile
      where profile.email_normalized = lower(btrim(v_application.email))
         or profile.student_id_normalized = lower(regexp_replace(btrim(v_application.student_id), '\s+', '', 'g'))
    ) then
      raise exception 'Email or Student ID is already linked to another profile' using errcode = '23505';
    end if;

    v_previous_account_status := null;

    insert into public.volunteer_profiles (
      auth_user_id,
      full_name,
      student_id,
      email,
      phone,
      academic_department,
      program,
      batch,
      member_category,
      profile_photo_path,
      account_status,
      onboarding_status,
      joined_at,
      approved_at
    )
    values (
      auth.uid(),
      btrim(v_application.full_name),
      v_application.student_id,
      lower(btrim(v_application.email)),
      v_application.phone,
      v_application.department,
      v_application.program,
      v_application.batch,
      v_application.registration_type,
      p_profile_photo_url,
      case when v_application.registration_type = 'general_member' then 'approved' else 'pending' end,
      case when v_application.registration_type = 'general_member' then 'approved' else 'submitted' end,
      case when v_application.registration_type = 'general_member' then now() else null end,
      case when v_application.registration_type = 'general_member' then now() else null end
    )
    returning * into v_profile;
  end if;

  v_next_status := case
    when v_application.registration_type = 'general_member' then 'approved'
    else 'pending_panel_approval'
  end;

  update public.membership_applications
  set volunteer_profile_id = v_profile.id,
      email_verified_at = v_auth_user.email_confirmed_at,
      phone_verified_at = v_auth_user.phone_confirmed_at,
      status = v_next_status,
      reviewed_at = case when v_next_status = 'approved' then now() else reviewed_at end
  where id = v_application.id;

  if v_application.status is distinct from v_next_status then
    insert into public.membership_application_status_history (
      membership_application_id,
      previous_status,
      new_status,
      changed_by,
      reason
    )
    values (
      v_application.id,
      v_application.status,
      v_next_status,
      null,
      case
        when v_next_status = 'approved' then 'Email and phone verified; General Member activated automatically'
        else 'Email and phone verified; Panel Member request awaiting approval'
      end
    );
  end if;

  if v_application.registration_type = 'general_member'
    and v_previous_account_status is distinct from 'approved' then
    insert into public.volunteer_status_history (
      volunteer_profile_id,
      previous_status,
      new_status,
      changed_by,
      reason
    )
    values (
      v_profile.id,
      v_previous_account_status,
      'approved',
      null,
      'Verified General Member registration'
    );
  end if;

  perform public.ensure_notification_preferences(v_profile.id);

  perform public.write_club_audit_log(
    case
      when v_application.registration_type = 'general_member' then 'registration.general_member_activated'
      else 'registration.panel_member_requested'
    end,
    'volunteer_profile',
    v_profile.id,
    v_application.requested_department_id,
    jsonb_build_object(
      'registration_type', v_application.registration_type,
      'prior_membership_status', v_application.prior_membership_status,
      'application_id', v_application.id,
      'requested_position_id', v_application.requested_position_id,
      'verification', 'email_and_phone'
    )
  );

  return query select v_profile.id, v_next_status, v_application.registration_type;
end;
$$;

revoke all on function public.finalize_uiussc_registration(text) from public, anon;
grant execute on function public.finalize_uiussc_registration(text) to authenticated;

-- Optional registration photos are public club profile images. Upload remains owner-scoped.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'profile-photos',
  'profile-photos',
  true,
  2097152,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = true,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Users can upload own registration profile photo" on storage.objects;
create policy "Users can upload own registration profile photo"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'profile-photos'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users can update own registration profile photo" on storage.objects;
create policy "Users can update own registration profile photo"
on storage.objects
for update
to authenticated
using (
  bucket_id = 'profile-photos'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'profile-photos'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Users can delete own registration profile photo" on storage.objects;
create policy "Users can delete own registration profile photo"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'profile-photos'
  and (storage.foldername(name))[1] = auth.uid()::text
);

select public.write_club_audit_log(
  'registration.phase1_foundation_ready',
  'registration_email_domain',
  null,
  null,
  jsonb_build_object(
    'identity', 'auth.users_to_volunteer_profiles',
    'general_member_activation', 'verified_automatic',
    'panel_member_activation', 'pending_approval'
  )
);
