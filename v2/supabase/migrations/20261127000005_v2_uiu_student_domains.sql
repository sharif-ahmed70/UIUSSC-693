-- Real UIU student email domains.
--
-- Source: the domain part of about 300 UIU emails the club collected (domains counted, no address
-- kept anywhere). Every clean UIU student address used one program subdomain of uiu.ac.bd.
-- Listed explicitly instead of "any *.uiu.ac.bd": bare uiu.ac.bd and department subdomains
-- can belong to staff or faculty, and the blood service is for currently enrolled students.
-- A new program subdomain is one insert (see DECISIONS.md D9).

insert into private.student_email_domains (domain, include_subdomains) values
  ('bscse.uiu.ac.bd', false),   -- Computer Science and Engineering
  ('bba.uiu.ac.bd', false),     -- Business Administration
  ('bba-ais.uiu.ac.bd', false), -- BBA in Accounting Information Systems
  ('bseee.uiu.ac.bd', false),   -- Electrical and Electronic Engineering
  ('bsce.uiu.ac.bd', false),    -- Civil Engineering
  ('bsds.uiu.ac.bd', false),    -- Data Science
  ('bsbge.uiu.ac.bd', false),   -- Biotechnology and Genetic Engineering
  ('bpharm.uiu.ac.bd', false),  -- Pharmacy
  ('bseco.uiu.ac.bd', false),   -- Economics
  ('bsseds.uiu.ac.bd', false),  -- Environment and Development Studies
  ('baeng.uiu.ac.bd', false)    -- English
on conflict (domain) do update set is_active = true;

-- Stricter check: exactly one "@", a plain local part, and the domain after it.
-- (The first version read the text after the first "@", so "x@bscse.uiu.ac.bd@gmail.com" passed.)
create or replace function private.is_student_email(p_email text)
returns boolean language sql stable security definer set search_path = '' as $$
  with e as (select lower(btrim(coalesce(p_email, ''))) as v)
  select e.v ~ '^[a-z0-9._%+-]+@[a-z0-9.-]+$'
    and exists (
      select 1 from private.student_email_domains d
      where d.is_active
        and (split_part(e.v, '@', 2) = d.domain
             or (d.include_subdomains and split_part(e.v, '@', 2) like '%.' || d.domain))
    )
  from e
$$;
revoke execute on function private.is_student_email(text) from public, anon, authenticated;

-- my_status also says whether the signed-in email is a student email, so the blood page can
-- tell a Gmail sign-in what to do before asking for name, ID and phone.
create or replace function public.my_status()
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'signed_in', auth.uid() is not null,
    'student_email', private.is_student_email((select u.email from auth.users u where u.id = auth.uid())),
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
revoke execute on function public.my_status() from public, anon;
grant execute on function public.my_status() to authenticated;
