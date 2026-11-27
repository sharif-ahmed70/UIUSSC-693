-- UIUSSC v2 / 004 public content
-- Campaigns (one link from announcement to results), updates (news and notices), photos,
-- committee by year and a few site texts. Anyone can read published content; only
-- content editors can write. Images live in the public "media" storage bucket.

create function public.is_content_editor()
returns boolean language sql stable security definer set search_path = '' as $$
  select private.has_role('content_editor')
$$;
-- Visitors need execute too: read policies call it (it simply returns false for them).
revoke execute on function public.is_content_editor() from public;
grant execute on function public.is_content_editor() to anon, authenticated;

create table public.campaigns (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and char_length(slug) between 3 and 80),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  summary text not null check (char_length(btrim(summary)) between 10 and 280),
  starts_on date not null,
  ends_on date not null,
  location text not null check (char_length(btrim(location)) between 2 and 200),
  cover_path text,
  -- up to three ways to take part: [{ "title", "detail", "link" }]
  ways jsonb not null default '[]'::jsonb
    check (jsonb_typeof(ways) = 'array' and jsonb_array_length(ways) <= 3),
  completed_at timestamptz,
  -- up to three result figures: [{ "value", "label" }]
  results jsonb not null default '[]'::jsonb
    check (jsonb_typeof(results) = 'array' and jsonb_array_length(results) <= 3),
  thanks_note text check (char_length(thanks_note) <= 1000),
  is_published boolean not null default false,
  published_at timestamptz,
  created_by uuid references auth.users (id) on delete set null,
  updated_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_on >= starts_on)
);
create index campaigns_public_idx on public.campaigns (is_published, starts_on desc);

create table public.updates (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and char_length(slug) between 3 and 80),
  title text not null check (char_length(btrim(title)) between 3 and 140),
  body text not null check (char_length(btrim(body)) between 1 and 5000),
  kind text not null default 'news' check (kind in ('news', 'notice')),
  is_pinned boolean not null default false,
  campaign_id uuid references public.campaigns (id) on delete set null,
  photo_path text,
  is_published boolean not null default false,
  published_at timestamptz,
  created_by uuid references auth.users (id) on delete set null,
  updated_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index updates_public_idx on public.updates (is_published, published_at desc);
create index updates_campaign_idx on public.updates (campaign_id);

create table public.photos (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid references public.campaigns (id) on delete cascade,
  path text not null unique,
  caption text check (char_length(caption) <= 200),
  sort integer not null default 0,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);
create index photos_campaign_idx on public.photos (campaign_id, sort);

create table public.committee_members (
  id uuid primary key default gen_random_uuid(),
  year integer not null check (year between 2000 and 2100),
  name text not null check (char_length(btrim(name)) between 2 and 80),
  position text not null check (char_length(btrim(position)) between 2 and 80),
  sort integer not null default 0,
  created_at timestamptz not null default now()
);
create index committee_members_year_idx on public.committee_members (year, sort);

create table public.site_settings (
  key text primary key check (key in (
    'tagline', 'about', 'contact_email', 'contact_phone', 'facebook_url',
    'office', 'volunteer_form_url', 'donor_form_url'
  )),
  value text not null check (char_length(value) <= 3000),
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Bookkeeping: who changed what, publish time, audit trail.
-- ---------------------------------------------------------------------------
-- Row ids go in their own column: a uuid can contain 10+ consecutive digits,
-- which the audit log's no-phone-number check would reject inside detail.
alter table private.audit_events add column if not exists subject_id uuid;

create function private.content_stamp()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name in ('campaigns', 'updates') then
    if tg_op = 'INSERT' then
      new.created_by := auth.uid();
      new.created_at := now();
    end if;
    new.updated_by := auth.uid();
    new.updated_at := now();
    if new.is_published and new.published_at is null then
      new.published_at := now();
    end if;
  elsif tg_table_name = 'photos' and tg_op = 'INSERT' then
    new.created_by := auth.uid();
  elsif tg_table_name = 'site_settings' then
    new.updated_by := auth.uid();
    new.updated_at := now();
  end if;
  return new;
end;
$$;

create function private.content_audit()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_row jsonb := to_jsonb(coalesce(new, old));
begin
  insert into private.audit_events (actor_id, action, subject_id, detail, created_at)
  values (
    auth.uid(),
    'CONTENT_' || upper(tg_op),
    (v_row ->> 'id')::uuid,
    jsonb_build_object('table', tg_table_name, 'key', v_row ->> 'key', 'published', v_row -> 'is_published'),
    now()
  );
  return coalesce(new, old);
end;
$$;

do $$
declare
  t text;
begin
  foreach t in array array['campaigns', 'updates', 'photos', 'site_settings'] loop
    execute format('create trigger %I before insert or update on public.%I for each row execute function private.content_stamp()', t || '_stamp', t);
  end loop;
  foreach t in array array['campaigns', 'updates', 'photos', 'committee_members', 'site_settings'] loop
    execute format('create trigger %I after insert or update or delete on public.%I for each row execute function private.content_audit()', t || '_audit', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.campaigns enable row level security;
alter table public.updates enable row level security;
alter table public.photos enable row level security;
alter table public.committee_members enable row level security;
alter table public.site_settings enable row level security;

create policy "Published campaigns are public" on public.campaigns
  for select to anon, authenticated using (is_published or (select public.is_content_editor()));
create policy "Published updates are public" on public.updates
  for select to anon, authenticated using (is_published or (select public.is_content_editor()));
create policy "Photos of published campaigns are public" on public.photos
  for select to anon, authenticated using (
    campaign_id is null
    or exists (select 1 from public.campaigns c where c.id = campaign_id and c.is_published)
    or (select public.is_content_editor())
  );
create policy "Committee is public" on public.committee_members for select to anon, authenticated using (true);
create policy "Site texts are public" on public.site_settings for select to anon, authenticated using (true);

do $$
declare
  t text;
begin
  foreach t in array array['campaigns', 'updates', 'photos', 'committee_members', 'site_settings'] loop
    execute format('create policy "Editors insert" on public.%I for insert to authenticated with check ((select public.is_content_editor()))', t);
    execute format('create policy "Editors update" on public.%I for update to authenticated using ((select public.is_content_editor())) with check ((select public.is_content_editor()))', t);
    execute format('create policy "Editors delete" on public.%I for delete to authenticated using ((select public.is_content_editor()))', t);
    execute format('revoke insert, update, delete, truncate on public.%I from anon', t);
  end loop;
end;
$$;

revoke all on all functions in schema private from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Image storage: public read, editors write. Images are resized in the browser first.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('media', 'media', true, 5242880, array['image/webp', 'image/jpeg', 'image/png'])
on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "Editors upload media" on storage.objects for insert to authenticated
  with check (bucket_id = 'media' and (select public.is_content_editor()));
create policy "Editors update media" on storage.objects for update to authenticated
  using (bucket_id = 'media' and (select public.is_content_editor()));
create policy "Editors delete media" on storage.objects for delete to authenticated
  using (bucket_id = 'media' and (select public.is_content_editor()));
