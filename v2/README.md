# UIUSSC v2

পুরোনো প্ল্যাটফর্মের (টাস্ক, KPI, অ্যাটেনডেন্স) জায়গায় একটি ছোট, সহজে হস্তান্তরযোগ্য সংস্করণ।
পুরোনো কাজ ব্রাঞ্চ `archive/pre-v2-snapshot-2026-11-27`-এ সংরক্ষিত আছে।

এখন যা আছে: পাবলিক সাইট, মোবাইল এডিটর আর ব্লাড সেবা (সুইচ দিয়ে বন্ধ রাখা যায়)। লাইভ করার ধাপ: [LAUNCH.md](LAUNCH.md)।

## লোকালে চালানো

Docker Desktop চালু থাকতে হবে। রিপোর রুট ফোল্ডার থেকে:

```powershell
npx -y supabase@3.4.0 start --workdir v2      # প্রথমবার কয়েক GB ডাউনলোড
npx -y supabase@3.4.0 db reset --workdir v2   # migration + কাল্পনিক seed নতুন করে
npx -y supabase@3.4.0 test db --workdir v2    # সব পরীক্ষা
npx -y supabase@3.4.0 stop --workdir v2
```

Studio: http://127.0.0.1:54323 · লোকাল ইমেইল (লগইন কোড): http://127.0.0.1:54324

### ওয়েব অ্যাপ (`v2/web`)

```powershell
cd v2/web
copy .env.example .env.local   # তারপর PUBLISHABLE_KEY বসান (npx supabase status --workdir ..)
npm install
npm run dev                    # http://localhost:3100
```

| পাতা | কে ব্যবহার করবেন |
| --- | --- |
| `/`, `/about`, `/campaigns`, `/campaigns/[slug]`, `/updates`, `/gallery`, `/join` | সবাই: পাবলিক সাইট (৫টি মেনু আর হেডারে "রক্ত চাই") |
| `/edit`, `/edit/campaign/[id]`, `/edit/update/[id]`, `/edit/site` | কনটেন্ট সম্পাদক: ক্যাম্পেইন, আপডেট, ছবি, ক্যাম্পেইন শেষ করা, কমিটি, সাইটের তথ্য |
| `/blood` | শিক্ষার্থী: শুরু, লগইন, একবার যাচাই |
| `/blood/new` | শিক্ষার্থী: ৬টি তথ্যে রিকোয়েস্ট |
| `/blood/request` | শিক্ষার্থী: কার্ড, একটি করে নম্বর, ফলাফল, সাহায্য চাই |
| `/coordinator`, `/coordinator/[id]` | ব্লাড কো-অর্ডিনেটর: খোলা রিকোয়েস্ট, টাইমলাইন, অতিরিক্ত নম্বর, এলাকা |
| `/donor/[token]` | ডোনার (লগইন ছাড়া): তথ্য ঠিক করা, বিরতি, সম্মতি, মুছে ফেলা |

লগইন হয় ইমেইলে আসা ৬ সংখ্যার কোড দিয়ে। আসল প্রজেক্টে Auth > Email Templates > Magic Link-এ
`supabase/templates/magic_link.html`-এর লেখাটা বসাতে হবে, নইলে ইমেইলে কোড যাবে না।

কাউকে সম্পাদক বা কো-অর্ডিনেটর বানাতে (Supabase SQL editor-এ, ইমেইল বদলে):

```sql
insert into private.user_roles (user_id, role)
select id, 'content_editor' from auth.users where email = 'name@bscse.uiu.ac.bd';
-- ব্লাড টিমের জন্য role হবে 'blood_coordinator'
```

ক্যাম্পেইনের ছবি ফোনেই ১৬০০ পিক্সেলের WebP-তে ছোট হয়ে `media` বাকেটে যায়। এই বাকেট পাবলিক, কিন্তু শুধু সম্পাদক সেখানে লিখতে পারেন।

ডোনারের নম্বর শুধু সার্ভার থেকে, খোলার মুহূর্তে আসে। সেটা পাতার মেমরিতেই থাকে, ব্রাউজারে কোথাও সেভ হয় না।

## ফাইল

| ফাইল | কী আছে |
| --- | --- |
| `supabase/migrations/…01_v2_core.sql` | প্রাইভেট স্কিমা, সেটিংস, পরীক্ষার ঘড়ি, ভূমিকা, এলাকা, হাসপাতাল, ট্রাইমেস্টার, শিক্ষার্থী যাচাই |
| `supabase/migrations/…02_v2_blood_matching.sql` | রিকোয়েস্ট, কার্ড, একটি করে নম্বর খোলা, hold, কোটা, কলের ফলাফল, সাহায্য, কো-অর্ডিনেটর |
| `supabase/migrations/…03_v2_donor_self_service.sql` | ডোনারের ব্যক্তিগত লিংক, বিরতি, সম্মতি, প্রত্যাহার, অপব্যবহার রিপোর্ট, ডোনার যোগ |
| `supabase/migrations/…04_v2_public_content.sql` | ক্যাম্পেইন, আপডেট, ছবি, কমিটি, সাইটের তথ্য, `media` বাকেট |
| `supabase/migrations/…05_v2_uiu_student_domains.sql` | UIU-র ১১টি প্রোগ্রাম ইমেইল ডোমেইন |
| `supabase/migrations/…06_v2_blood_switch.sql` | ব্লাড সেবার চালু/বন্ধ সুইচ (নতুন প্রজেক্টে বন্ধ) |
| `supabase/migrations/…07_v2_english_area_names.sql` | রিকোয়েস্ট আর কো-অর্ডিনেটর তালিকায় এলাকার ইংরেজি নাম |
| `supabase/migrations/…08_v2_blood_phase1.sql` | রিকোয়েস্টের বিবরণ, তিন ধাপে খোঁজ, দুই রিপোর্টের নিয়ম, রিভিউ নিষ্পত্তি, ডোনারের নিজে নাম লেখানো |
| `handoff/` | Codex (ডিজাইন) আর Antigravity (কোড)-এর জন্য তৈরি প্রম্পট |
| `supabase/checks/launch_check.sql` | আসল প্রজেক্টে লাইভের আগে চালানোর পরীক্ষা (কিছু বদলায় না) |
| `supabase/seed.sql` | শুধু লোকাল/পরীক্ষা: এলাকা, উদাহরণ হাসপাতাল, ৪০ জন কাল্পনিক ডোনার (`+88010…`) |
| `supabase/tests/*.test.sql` | ১১৬টি পরীক্ষা: দুই শিক্ষার্থীর পরিস্থিতি, কোটা, প্রাইভেসি, ডোনার লিংক, ডোমেইন, সুইচ, কনটেন্টের অনুমতি |
| `DECISIONS.md` | কোন সিদ্ধান্ত নেওয়া হয়েছে আর কোনটা টিমের কাছে বাকি |

## নিরাপত্তার মূল নিয়ম

- সব ব্লাড টেবিল `private` স্কিমায়। Data API এই স্কিমা দেখায় না। `anon` বা `authenticated` সরাসরি কোনো সারি পড়তে পারে না।
- ডোনারের নম্বর পাওয়ার একমাত্র পথ `public.reveal_donor_contact(request_id, card_id)`। প্রতিবার যাচাই করে, একটি নম্বরই ফেরত দেয়।
- কার্ড, টাইমলাইন আর লগে কোনো ফোন নম্বর থাকে না। `private.audit_events` ১০ বা বেশি অঙ্কের সংখ্যা রাখতেই দেয় না।
- সব সংখ্যা (৫টি নম্বর, ৩০ মিনিট hold ইত্যাদি) `private.settings` টেবিলে। কোড না বদলে টিম বদলাতে পারে।
- আসল পাইলট প্রজেক্টে `seed.sql` কখনও চালাবেন না। সেখানে `use_fictional_donors`, `allow_test_phone_prefix` আর `allow_fake_clock` তিনটিই `false` থাকবে।

## অ্যাপ যে RPC ডাকবে

শিক্ষার্থী: `verify_student_by_email`, `my_status`, `create_blood_request`, `get_my_request`,
`reveal_donor_contact`, `report_contact_outcome`, `request_help`, `add_nearby_area`, `close_blood_request`

কো-অর্ডিনেটর: `coord_open_requests`, `coord_request_timeline`, `coord_grant_reveals`, `coord_add_area`,
`coord_reveal_donor`, `coord_review_items`, `coord_verify_student`, `coord_suspend_student`

ডোনার (লগইন ছাড়া, লিংকের token দিয়ে): `donor_portal`, `donor_portal_update`, `donor_portal_set_consent`,
`donor_portal_pause`, `donor_portal_withdraw`, `donor_portal_report_misuse`

ভুল বা বাধার কারণ ফেরত আসে কোড হিসেবে (যেমন `TOO_SOON`, `daily_limit`, `busy`)। অ্যাপ এগুলোকে বাংলা বার্তায় দেখাবে।
