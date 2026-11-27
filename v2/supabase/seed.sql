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
