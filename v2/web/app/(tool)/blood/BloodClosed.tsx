import { getSettings } from '@/lib/content'
import { TeamHours } from '@/components/TeamHours'

// Shown while self-service is switched off (private.settings blood_self_service_open = false).
// The page still answers "I need blood, what now?" with a way to reach a person.
export async function BloodClosed() {
  const site = await getSettings()
  const phone = site.contact_phone?.trim()
  const email = site.contact_email?.trim()
  const facebook = site.facebook_url?.trim()

  return (
    <section className="grid gap-6">
      <div className="grid gap-2">
        <h1 className="text-3xl font-bold">রক্ত দরকার?</h1>
        <p className="text-muted">ক্লাবের ব্লাড টিমকে সরাসরি জানান। গ্রুপ, কত ব্যাগ, কোন হাসপাতাল আর কখন লাগবে, এটুকু বললেই টিম খোঁজা শুরু করবে।</p>
      </div>

      <div className="grid gap-3">
        {phone && (
          <a href={`tel:${phone.replace(/[^0-9+]/g, '')}`}
            className="flex min-h-14 flex-wrap items-center justify-center gap-x-1.5 rounded-lg bg-blood px-4 text-lg font-semibold text-white">
            কল করুন: <span className="tabular">{phone}</span>
          </a>
        )}
        {facebook && (
          <a href={facebook} rel="noopener"
            className="grid min-h-12 place-items-center rounded-lg border border-line bg-sheet font-semibold">
            Facebook পেজে মেসেজ দিন
          </a>
        )}
        {email && (
          <a href={`mailto:${email}`} className="flex min-h-12 flex-wrap items-center justify-center gap-x-1.5 rounded-lg border border-line bg-sheet px-4 font-semibold">
            ইমেইল: <span className="break-all">{email}</span>
          </a>
        )}
      </div>

      <TeamHours always />

      <div className="grid gap-2 rounded-xl bg-sheet p-5 text-[15px]">
        <p className="font-semibold">অপেক্ষা না করে এগুলোও করুন</p>
        <ul className="grid list-disc gap-1 pl-5 text-muted">
          <li>যে হাসপাতালে ভর্তি, সেখানকার ব্লাড ব্যাংকে খোঁজ নিন।</li>
          <li>পরিবার আর বন্ধুদের মধ্যে একই গ্রুপের কেউ আছেন কি না জিজ্ঞেস করুন।</li>
          <li>জীবন-ঝুঁকি থাকলে এখনই ৯৯৯-এ কল করুন। আমরা জরুরি চিকিৎসা সেবা নই।</li>
        </ul>
      </div>

      <p className="text-[15px] text-muted">
        চলতি UIU শিক্ষার্থীরা নিজেরাই রক্তদাতা খুঁজে কল করতে পারবেন, এমন অনলাইন সেবা আসছে।
      </p>
    </section>
  )
}
