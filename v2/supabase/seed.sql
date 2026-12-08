-- Local / fictional-data test project only. Never run this against the real pilot project.
-- All donor numbers start with +88010, a range not issued to Bangladeshi mobile operators
-- (verify against the BTRC numbering plan before the team test).

update private.settings set value = 'true'
where key in ('use_fictional_donors', 'allow_test_phone_prefix', 'blood_self_service_open');

-- Student email domains come from migration 20261127000005 (real UIU program subdomains).

insert into private.trimesters (id, starts_on, ends_on) values
  ('2026-fall', '2026-09-01', '2026-12-31'),
  ('2027-spring', '2027-01-01', '2027-04-30')
on conflict do nothing;

insert into public.areas (id, name_bn, name_en) values
  ('badda', 'বাড্ডা', 'Badda'),
  ('rampura', 'রামপুরা', 'Rampura'),
  ('gulshan', 'গুলশান', 'Gulshan'),
  ('mohakhali', 'মহাখালী', 'Mohakhali'),
  ('uttara', 'উত্তরা', 'Uttara'),
  ('mirpur', 'মিরপুর', 'Mirpur'),
  ('pallabi', 'পল্লবী', 'Pallabi'),
  ('shyamoli', 'শ্যামলী', 'Shyamoli'),
  ('mohammadpur', 'মোহাম্মদপুর', 'Mohammadpur'),
  ('dhanmondi', 'ধানমন্ডি', 'Dhanmondi'),
  ('shahbag', 'শাহবাগ', 'Shahbag')
on conflict do nothing;

insert into public.area_neighbors (area_id, neighbor_id)
select a, b from (values
  ('badda', 'rampura'), ('badda', 'gulshan'), ('gulshan', 'mohakhali'), ('mirpur', 'pallabi'),
  ('mirpur', 'shyamoli'), ('shyamoli', 'mohammadpur'), ('mohammadpur', 'dhanmondi'),
  ('dhanmondi', 'shahbag'), ('mohakhali', 'shahbag')
) p(a, b)
union all
select b, a from (values
  ('badda', 'rampura'), ('badda', 'gulshan'), ('gulshan', 'mohakhali'), ('mirpur', 'pallabi'),
  ('mirpur', 'shyamoli'), ('shyamoli', 'mohammadpur'), ('mohammadpur', 'dhanmondi'),
  ('dhanmondi', 'shahbag'), ('mohakhali', 'shahbag')
) p(a, b)
on conflict do nothing;

insert into public.hospitals (name, area_id) values
  ('Example Hospital 1', 'mirpur'),
  ('Example Hospital 2', 'mirpur'),
  ('Example Hospital 3', 'shahbag'),
  ('Example Hospital 4', 'badda'),
  ('Example Hospital 5', 'uttara')
on conflict do nothing;

-- Fictional donors: every blood group in every area (3 each), so a local test always finds cards.
-- Each donor can also travel to one neighbouring area. Every tenth has not consented yet.
select private.add_donor(
  'Test-' || n,
  g.grp,
  '+88010' || lpad(n::text, 8, '0'),
  null,
  array[a.id] || coalesce((select array_agg(nb.neighbor_id) from (
      select neighbor_id from public.area_neighbors where area_id = a.id order by neighbor_id limit 1) nb), '{}'),
  case when n % 5 = 0 then current_date - 200 when n % 7 = 0 then current_date - 30 else null end,
  n % 10 <> 9,
  true,
  'fictional_seed'
)
from (
  select a.id, g.grp, k, row_number() over (order by a.id, g.grp, k) as n
  from public.areas a
  cross join unnest(array['A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-']) as g(grp)
  cross join generate_series(1, 3) k
) x
join public.areas a on a.id = x.id
join lateral (select x.grp) g on true;

-- ---------------------------------------------------------------------------
-- Example public content (local only; replace with real club content)
-- ---------------------------------------------------------------------------
insert into public.site_settings (key, value) values
  ('tagline', 'UIU students working together on winter relief, blood donation and emergency support. (Example)'),
  ('about', 'UIU Social Services Club (UIUSSC) is a volunteer club of United International University students. We run winter clothes drives, blood donation support and community campaigns. (Example text: the club will replace it.)'),
  ('contact_email', 'uiussc@example.com'),
  ('office', 'UIU Campus, Dhaka (Example)'),
  ('facebook_url', 'https://www.facebook.com/')
on conflict (key) do nothing;

insert into public.campaigns (slug, title, summary, starts_on, ends_on, location, ways, is_published)
values (
  'winter-clothes-2026',
  'Winter Clothes Distribution 2026',
  'We are collecting warm clothes and blankets for people struggling through the winter, and will distribute them. (Example)',
  current_date - 7, current_date + 18,
  'UIU Campus, club booth (Example)',
  '[{"title":"Donate clothes or blankets","detail":"Bring clean, usable warm clothes to the booth. 10 am to 4 pm.","link":""},
    {"title":"Volunteer","detail":"Help on sorting and distribution days.","link":"https://forms.gle/example"}]'::jsonb,
  true
);

insert into public.campaigns (slug, title, summary, starts_on, ends_on, location, ways, completed_at, results, thanks_note, is_published)
values (
  'blood-camp-2026-spring',
  'Campus Blood Donation Camp (Example)',
  'A one-day blood donation camp on campus, run with a blood bank. (Example)',
  current_date - 200, current_date - 200,
  'UIU Campus (Example)',
  '[]'::jsonb, now() - interval '199 days',
  '[{"value":"85","label":"bags of blood"},{"value":"30","label":"volunteers"}]'::jsonb,
  'Thank you to everyone who donated and helped. (Example)',
  true
);

insert into public.updates (slug, title, body, kind, is_pinned, campaign_id, is_published)
select 'winter-week-one', 'First week: clothes are coming in',
  'Lots of clothes reached the booth in the first week. Collection continues until the last day of the campaign. (Example)',
  'news', false, id, true
from public.campaigns where slug = 'winter-clothes-2026';

insert into public.updates (slug, title, body, kind, is_pinned, is_published) values
  ('volunteer-meeting', 'Volunteer meeting on Thursday',
   'All volunteers meet in the club room on Thursday at 1 pm. (Example)', 'notice', true, true);

insert into public.committee_members (year, name, position, sort) values
  (2026, 'Example Member 1', 'President', 1),
  (2026, 'Example Member 2', 'General Secretary', 2),
  (2026, 'Example Member 3', 'Blood Coordinator', 3);
