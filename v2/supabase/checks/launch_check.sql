-- Launch check for the REAL project. Paste into Supabase Dashboard > SQL Editor and run.
-- Read-only: it changes nothing. Every row should say ok = true before the site is announced.
-- Rows marked "phase B" only matter when the blood self-service pilot is switched on.

with s as (
  select key, value #>> '{}' as v from private.settings
), site as (
  select key, btrim(value) as v from public.site_settings
)
select * from (values
  -- Test switches must be off in the real project.
  ('test flags off',
    not exists (select 1 from s where key in ('use_fictional_donors', 'allow_test_phone_prefix', 'allow_fake_clock') and v = 'true'),
    'seed.sql চালানো হলে এগুলো true হয়। আসল প্রজেক্টে seed কখনো চালানো যাবে না।'),
  ('no fictional donors',
    not exists (select 1 from private.donor_contacts where phone_e164 like '+88010%'),
    '+88010 দিয়ে শুরু নম্বর শুধু পরীক্ষার ডোনারের।'),
  ('no example content',
    not exists (select 1 from public.campaigns where title || summary || location ~* '(example|উদাহরণ)')
    and not exists (select 1 from public.updates where title || body ~* '(example|উদাহরণ)')
    and not exists (select 1 from site where v ~* '(example|উদাহরণ)')
    and not exists (select 1 from public.hospitals where name ~* '(example|উদাহরণ)')
    and not exists (select 1 from public.committee_members where name ~* '(example|উদাহরণ)'),
    '"Example" বা "উদাহরণ" লেখা কোথাও থাকা চলবে না।'),

  -- The public site.
  ('club phone or Facebook set',
    exists (select 1 from site where key in ('contact_phone', 'facebook_url') and v <> ''),
    'ব্লাড সেবা বন্ধ থাকলে "রক্ত চাই" পাতায় শুধু এগুলোই দেখায়। ফোন নম্বর দেওয়াই সবচেয়ে ভালো।'),
  ('about text set',
    exists (select 1 from site where key = 'about' and char_length(v) > 40),
    'এডিটর > সাইটের তথ্য থেকে।'),
  ('a published campaign',
    exists (select 1 from public.campaigns where is_published),
    'অন্তত একটি ক্যাম্পেইন প্রকাশ করুন, যাতে হোম পেজ খালি না দেখায়।'),
  ('two content editors',
    (select count(*) from private.user_roles where role = 'content_editor') >= 2,
    'একজন না থাকলেও যেন আরেকজন সাইট হালনাগাদ করতে পারেন।'),
  ('media bucket exists',
    exists (select 1 from storage.buckets where id = 'media' and public),
    'migration 04 এটা বানায়।'),
  ('student email domains',
    (select count(*) from private.student_email_domains where is_active) >= 11
    and not exists (select 1 from private.student_email_domains where domain = 'student.uiu.ac.bd'),
    'migration 05 এগুলো বসায়।'),

  -- Phase B: blood self-service pilot.
  ('phase B: current trimester set',
    exists (select 1 from private.trimesters where now()::date between starts_on and ends_on),
    'যাচাই এই তারিখ পর্যন্ত বৈধ থাকে। না থাকলে যাচাই হবে না।'),
  ('phase B: real hospitals',
    (select count(*) from public.hospitals where is_active) >= 5,
    'হাসপাতাল আর এলাকার আসল তালিকা।'),
  ('phase B: two coordinators',
    (select count(*) from private.user_roles where role = 'blood_coordinator') >= 2,
    'পাইলটে অন্তত ২ জন কো-অর্ডিনেটর।'),
  ('phase B: donors with direct-share consent',
    exists (select 1 from private.donors where consent_direct_share),
    'সম্মতি দেওয়া ডোনার import না হলে কার্ড আসবে না।')
) as t(check_name, ok, note)
union all
select 'blood self-service is ' || case when private.setting_bool('blood_self_service_open') then 'OPEN' else 'closed' end,
  true, 'ধাপ ক-তে closed থাকবে। খোলা: update private.settings set value = ''true'' where key = ''blood_self_service_open'';';
