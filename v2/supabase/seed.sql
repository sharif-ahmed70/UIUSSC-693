-- Local / fictional-data test project only. Never run this against the real pilot project.
-- All donor numbers start with +88010, a range not issued to Bangladeshi mobile operators
-- (verify against the BTRC numbering plan before the team test).

update private.settings set value = 'true' where key in ('use_fictional_donors', 'allow_test_phone_prefix');

insert into private.student_email_domains (domain, include_subdomains) values
  ('student.uiu.ac.bd', false)
on conflict do nothing;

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
  ('উদাহরণ হাসপাতাল ১', 'mirpur'),
  ('উদাহরণ হাসপাতাল ২', 'mirpur'),
  ('উদাহরণ হাসপাতাল ৩', 'shahbag'),
  ('উদাহরণ হাসপাতাল ৪', 'badda'),
  ('উদাহরণ হাসপাতাল ৫', 'uttara')
on conflict do nothing;

-- 40 fictional donors spread across groups and areas.
select private.add_donor(
  'পরীক্ষা-' || i,
  (array['A+', 'B+', 'O+', 'AB+', 'A-', 'B-', 'O-', 'AB-'])[1 + (i % 8)],
  '+88010' || lpad(i::text, 8, '0'),
  null,
  case i % 4
    when 0 then array['mirpur', 'pallabi']
    when 1 then array['badda', 'rampura', 'gulshan']
    when 2 then array['shahbag', 'dhanmondi']
    else array['uttara']
  end,
  case when i % 5 = 0 then current_date - 200 else null end,
  i % 10 <> 9,           -- every tenth donor has not consented yet
  true,
  'fictional_seed'
)
from generate_series(1, 40) i;

-- ---------------------------------------------------------------------------
-- Example public content (local only; replace with real club content)
-- ---------------------------------------------------------------------------
insert into public.site_settings (key, value) values
  ('tagline', 'UIU-র শিক্ষার্থীরা মিলে শীতবস্ত্র, রক্তদান আর জরুরি সহায়তায় কাজ করি।'),
  ('about', 'UIU Social Services Club (UIUSSC) ইউনাইটেড ইন্টারন্যাশনাল ইউনিভার্সিটির শিক্ষার্থীদের একটি স্বেচ্ছাসেবী ক্লাব। আমরা শীতবস্ত্র বিতরণ, রক্তদান সহায়তা আর বিভিন্ন সামাজিক ক্যাম্পেইন করি। (উদাহরণ লেখা, ক্লাব নিজের ভাষায় বদলাবে।)'),
  ('contact_email', 'uiussc@example.com'),
  ('office', 'UIU ক্যাম্পাস (উদাহরণ)'),
  ('facebook_url', 'https://www.facebook.com/')
on conflict (key) do nothing;

insert into public.campaigns (slug, title, summary, starts_on, ends_on, location, ways, is_published)
values (
  'winter-clothes-2026',
  'Winter Clothes Distribution 2026',
  'শীতে কষ্টে থাকা মানুষের জন্য গরম কাপড় আর কম্বল সংগ্রহ করে বিতরণ করা হবে। (উদাহরণ)',
  current_date - 7, current_date + 18,
  'UIU ক্যাম্পাস, ক্লাব বুথ (উদাহরণ)',
  '[{"title":"কাপড় বা কম্বল দিন","detail":"পরিষ্কার, ব্যবহারযোগ্য গরম কাপড় বুথে জমা দিন। সকাল ১০টা থেকে বিকেল ৪টা।","link":""},
    {"title":"ভলান্টিয়ার হোন","detail":"বাছাই আর বিতরণের দিনে হাত লাগান।","link":"https://forms.gle/example"}]'::jsonb,
  true
);

insert into public.campaigns (slug, title, summary, starts_on, ends_on, location, ways, completed_at, results, thanks_note, is_published)
values (
  'blood-camp-2026-spring',
  'ক্যাম্পাস রক্তদান ক্যাম্প (উদাহরণ)',
  'একটি ব্লাড ব্যাংকের সঙ্গে মিলে ক্যাম্পাসে একদিনের রক্তদান ক্যাম্প। (উদাহরণ)',
  current_date - 200, current_date - 200,
  'UIU ক্যাম্পাস (উদাহরণ)',
  '[]'::jsonb, now() - interval '199 days',
  '[{"value":"৮৫","label":"ব্যাগ রক্ত"},{"value":"৩০","label":"ভলান্টিয়ার"}]'::jsonb,
  'যাঁরা রক্ত দিয়েছেন আর সাহায্য করেছেন, সবাইকে ধন্যবাদ। (উদাহরণ)',
  true
);

insert into public.updates (slug, title, body, kind, is_pinned, campaign_id, is_published)
select 'winter-week-one', 'প্রথম সপ্তাহে কাপড় জমা পড়েছে',
  'প্রথম সপ্তাহে বুথে অনেক কাপড় জমা পড়েছে। জমা চলবে ক্যাম্পেইনের শেষ দিন পর্যন্ত। (উদাহরণ)',
  'news', false, id, true
from public.campaigns where slug = 'winter-clothes-2026';

insert into public.updates (slug, title, body, kind, is_pinned, is_published) values
  ('volunteer-meeting', 'ভলান্টিয়ার মিটিং বৃহস্পতিবার',
   'বৃহস্পতিবার দুপুর ১টায় ক্লাব রুমে সব ভলান্টিয়ারের মিটিং। (উদাহরণ)', 'notice', true, true);

insert into public.committee_members (year, name, position, sort) values
  (2026, 'উদাহরণ সদস্য ১', 'সভাপতি', 1),
  (2026, 'উদাহরণ সদস্য ২', 'সাধারণ সম্পাদক', 2),
  (2026, 'উদাহরণ সদস্য ৩', 'ব্লাড কো-অর্ডিনেটর', 3);
