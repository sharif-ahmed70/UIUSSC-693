# ধাপ ক: ওয়েবসাইট লাইভ করার চেকলিস্ট

এই ধাপে শুধু পাবলিক সাইট আর এডিটর চালু হবে। "রক্ত চাই" পাতায় ব্লাড টিমের ফোন, Facebook আর ইমেইল দেখাবে।
নিজে ডোনার খোঁজার অংশ বন্ধ থাকবে (`blood_self_service_open = false`, নতুন প্রজেক্টে এটাই ডিফল্ট)।
এই ধাপে কারও ব্যক্তিগত তথ্য লাগে না।

খরচ: Supabase Free আর Vercel Hobby দিয়ে ০ টাকা। শুধু নিজস্ব ডোমেইন নিলে বছরে তার দাম।

## ১. অ্যাকাউন্ট (টিম ঠিক করবে)

- [ ] ক্লাবের নামে একটি Gmail খুলুন। Supabase, Vercel আর ডোমেইন সব এই ঠিকানায় থাকবে। কারও ব্যক্তিগত ঠিকানায় নয়।
- [ ] ২ জনকে অ্যাডমিন করুন, যাতে একজন চলে গেলেও অ্যাক্সেস না হারায়। প্রতি বছর কমিটি বদলের সময় হস্তান্তর করুন।
- [ ] GitHub রিপোতে Vercel-কে অ্যাক্সেস দেওয়ার অনুমতি রিপোর মালিকের কাছ থেকে নিন।

## ২. Supabase প্রজেক্ট

- [ ] ক্লাবের অ্যাকাউন্ট দিয়ে নতুন প্রজেক্ট খুলুন। Region: **Mumbai (ap-south-1)**, ঢাকা থেকে সবচেয়ে কাছে। ডেটাবেস পাসওয়ার্ড পাসওয়ার্ড-ম্যানেজারে রাখুন।
- [ ] রিপোর রুট থেকে migration পাঠান। **`seed.sql` কখনো আসল প্রজেক্টে চালাবেন না।**

  ```powershell
  npx -y supabase@3.4.0 login
  npx -y supabase@3.4.0 link --project-ref <প্রজেক্ট-আইডি> --workdir v2
  npx -y supabase@3.4.0 db push --workdir v2
  ```

- [ ] **Authentication > URL Configuration**: Site URL দিন সাইটের আসল ঠিকানা (যেমন `https://uiussc.org`)। Redirect URLs-এ সেটাই দিন।
- [ ] **Authentication > Email Templates > Magic Link**: `v2/supabase/templates/magic_link.html`-এর পুরো লেখা বসান। Subject দিন "Your UIUSSC login code"। এটা না করলে ইমেইলে কোড যাবে না, শুধু লিংক যাবে।
- [ ] **Authentication > Providers > Email**: OTP-র মেয়াদ ৬০০ সেকেন্ড (১০ মিনিট) করুন।
- [ ] **Authentication > SMTP Settings**: নিজস্ব SMTP বসাতেই হবে। Supabase-এর নিজের মেইল শুধু প্রজেক্ট টিমের ঠিকানায় যায়, আর ঘণ্টায় মাত্র কয়েকটা। Brevo বা Resend-এর ফ্রি প্ল্যানই যথেষ্ট। Sender হিসেবে ক্লাবের ঠিকানা দিন।
- [ ] **Project Settings > API Keys** থেকে Project URL আর publishable key কপি করুন (পরের ধাপে লাগবে)। secret বা service_role key কোথাও বসাবেন না, লাগে না।

## ৩. Vercel (ওয়েবসাইট)

- [ ] ক্লাবের Gmail দিয়ে Vercel-এ ঢুকে GitHub রিপোটা import করুন।
- [ ] **Root Directory**: `v2/web`। Framework আপনা-আপনি Next.js দেখাবে।
- [ ] **Environment Variables** (Production):

  | নাম | মান |
  | --- | --- |
  | `NEXT_PUBLIC_SUPABASE_URL` | Supabase-এর Project URL |
  | `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Supabase-এর publishable key |
  | `NEXT_PUBLIC_BLOOD_TEAM_HOURS` | যেমন `সকাল ৯টা থেকে রাত ১১টা` |

- [ ] **Settings > Functions > Region**: Mumbai (`bom1`), যাতে ডেটাবেসের পাশেই থাকে।
- [ ] Deploy করুন। কোন ব্রাঞ্চ লাইভ হবে, সেটা Settings > Git-এ ঠিক করুন (PR merge হলে `development`)।
- [ ] নিজস্ব ডোমেইন থাকলে Settings > Domains-এ যোগ করে DNS ঠিক করুন। তারপর Supabase-এর Site URL-ও সেই ঠিকানায় বদলান।

## ৪. সম্পাদক আর কনটেন্ট

- [ ] যাঁরা সম্পাদক হবেন, তাঁরা একবার সাইটের `/login` থেকে লগইন করুন (যেকোনো ইমেইল চলবে)। তারপর Supabase SQL Editor-এ:

  ```sql
  insert into private.user_roles (user_id, role)
  select id, 'content_editor' from auth.users where email in ('প্রথমজনের ইমেইল', 'দ্বিতীয়জনের ইমেইল');
  ```

- [ ] `/edit/site`-এ বসান: ট্যাগলাইন, আমাদের কথা, **ক্লাবের ফোন নম্বর**, ইমেইল, Facebook, অফিসের ঠিকানা, ভলান্টিয়ার আর ডোনার ফর্মের লিংক।
  ফোন নম্বরটাই ব্লাড সেবা বন্ধ থাকার সময় "রক্ত চাই" পাতার প্রধান বাটন। সেই নম্বর ব্লাড টিমের কেউ সবসময় ধরবেন, এটা নিশ্চিত করুন।
- [ ] এ বছরের কমিটি, অন্তত একটি ক্যাম্পেইন (ছবিসহ), আর ১–২টি আপডেট প্রকাশ করুন।

## ৫. চালুর আগে শেষ পরীক্ষা

- [ ] Supabase SQL Editor-এ `v2/supabase/checks/launch_check.sql` চালান। "phase B" ছাড়া সব সারিতে `ok = true` আসতে হবে।
- [ ] দুটো আলাদা ফোন থেকে দেখুন: হোম, ৫টা মেনু, একটি ক্যাম্পেইন, "রক্ত চাই" বাটন (কল বাটন চাপলে ঠিক নম্বরে কল যায় কি না)।
- [ ] একজন সম্পাদক ফোন থেকে লগইন করে একটি আপডেট লিখে প্রকাশ করুন, তারপর মুছে দিন। কোড ইমেইলে ১ মিনিটের মধ্যে আসা উচিত।
- [ ] এরপর Facebook পেজে লিংক দিন।

## চালুর পরে

- Supabase Free প্রজেক্ট টানা ৭ দিন কোনো ব্যবহার না হলে বন্ধ (pause) হয়ে যায়। সাইটে নিয়মিত লোক এলে সমস্যা নেই, তবে মাসে একবার ড্যাশবোর্ড খুলে দেখুন।
- Free প্ল্যানে স্বয়ংক্রিয় ব্যাকআপ ফেরত আনা যায় না। ধাপ খ-তে ডোনারের তথ্য আসার আগে Pro নেওয়া হবে কি না, টিম ঠিক করবে (DECISIONS.md)।
- কেউ সম্পাদকের দায়িত্ব ছাড়লে: `delete from private.user_roles where user_id = (select id from auth.users where email = '...');`

## ধাপ খ (পরে): ব্লাড সেবা চালু

DECISIONS.md-এর বাকি সিদ্ধান্ত হলে, আর `launch_check.sql`-এর "phase B" সারিগুলো `true` হলে, একটি লাইন চালালেই খুলে যাবে:

```sql
update private.settings set value = 'true' where key = 'blood_self_service_open';
```

সমস্যা হলে একই লাইনে `'false'` দিলে আবার বন্ধ হবে। যাদের রিকোয়েস্ট তখন খোলা থাকবে, তারা সেটা শেষ করতে পারবেন।
