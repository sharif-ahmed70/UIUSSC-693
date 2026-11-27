import Link from 'next/link'
import { campaignStatus, daysLeftBn, getCampaigns, getSettings, getUpdates, rangeBn } from '@/lib/content'
import { CampaignCard, Display, Page, UpdateRow } from '@/components/content'

export const dynamic = 'force-dynamic'

const work = [
  { title: 'শীতবস্ত্র ও ত্রাণ', text: 'শীতে কাপড় আর কম্বল, দুর্যোগে জরুরি সামগ্রী সংগ্রহ করে পৌঁছে দেওয়া।' },
  { title: 'রক্তদান সহায়তা', text: 'ক্যাম্পাসে রক্তদান ক্যাম্প, আর UIU শিক্ষার্থীদের জন্য রক্তদাতা খোঁজার সেবা।' },
  { title: 'সামাজিক ক্যাম্পেইন', text: 'সচেতনতা আর সহায়তার কাজ, যেখানে শিক্ষার্থীরা নিজেরাই হাত লাগান।' },
]

export default async function Home() {
  const [settings, campaigns, updates] = await Promise.all([getSettings(), getCampaigns(), getUpdates({ limit: 4 })])
  const running = campaigns.filter((c) => campaignStatus(c) === 'running')
  const upcoming = campaigns.filter((c) => campaignStatus(c) === 'upcoming')
  const done = campaigns.filter((c) => campaignStatus(c) === 'completed' && c.results.length > 0).slice(0, 3)
  const lead = running[0]

  return (
    <Page>
      <section className="grid gap-5">
        <Display className="max-w-3xl text-3xl sm:text-5xl">
          {settings.tagline ?? 'UIU-র শিক্ষার্থীরা মিলে মানুষের পাশে দাঁড়াই।'}
        </Display>
        <div className="flex flex-wrap gap-3">
          <Link href={lead ? `/campaigns/${lead.slug}` : '/campaigns'} className="rounded-lg bg-club px-5 py-3 font-semibold text-white hover:bg-[#9a3412]">
            এখন যা চলছে
          </Link>
          <Link href="/join" className="rounded-lg border border-ink px-5 py-3 font-semibold hover:bg-sheet">যুক্ত হোন</Link>
        </div>
      </section>

      {lead && (
        <section aria-labelledby="now" className="grid gap-4 rounded-2xl bg-ink p-5 text-white sm:grid-cols-[1fr_auto] sm:items-end sm:p-8">
          <div className="grid gap-2">
            <p id="now" className="text-[15px] text-white/70">এখন চলছে</p>
            <Display as="h2" className="text-2xl sm:text-4xl">{lead.title}</Display>
            <p className="text-white/85">{rangeBn(lead.starts_on, lead.ends_on)}। {lead.location}</p>
            {lead.ways.length > 0 && (
              <p className="text-white/85">অংশ নিতে পারেন: {lead.ways.map((w) => w.title).join(', ')}</p>
            )}
            <Link href={`/campaigns/${lead.slug}`} className="mt-2 justify-self-start rounded-lg bg-club px-5 py-3 font-semibold hover:bg-[#9a3412]">
              কীভাবে অংশ নেবেন
            </Link>
          </div>
          <p className="font-[family-name:var(--font-display)] text-5xl font-extrabold text-[#ffb489] sm:text-7xl">
            {daysLeftBn(lead.ends_on)}
          </p>
        </section>
      )}

      {(running.length > 1 || upcoming.length > 0) && (
        <section className="grid gap-4">
          <Display as="h2" className="text-2xl">{running.length > 1 ? 'আরও চলছে ও আসছে' : 'আসছে'}</Display>
          <div className="grid gap-4 sm:grid-cols-2">
            {[...running.slice(1), ...upcoming].map((c) => <CampaignCard key={c.id} c={c} />)}
          </div>
        </section>
      )}

      <section className="grid gap-4">
        <Display as="h2" className="text-2xl">আমরা যা করি</Display>
        <ul className="grid gap-4 sm:grid-cols-3">
          {work.map((w) => (
            <li key={w.title} className="grid gap-1 border-l-4 border-club pl-4">
              <span className="text-lg font-bold">{w.title}</span>
              <span className="text-[15px] text-muted">{w.text}</span>
            </li>
          ))}
        </ul>
      </section>

      <section className="grid gap-4">
        <Display as="h2" className="text-2xl">যেভাবে যুক্ত হতে পারেন</Display>
        <div className="grid gap-3 sm:grid-cols-3">
          <Link href={lead ? `/campaigns/${lead.slug}` : '/campaigns'} className="rounded-xl bg-sheet p-4 hover:outline hover:outline-ink">
            <span className="block font-bold">চলমান ক্যাম্পেইনে দান করুন</span>
            <span className="text-[15px] text-muted">কী লাগবে আর কোথায় দেবেন, ক্যাম্পেইনের পাতায় আছে।</span>
          </Link>
          <Link href="/join" className="rounded-xl bg-sheet p-4 hover:outline hover:outline-ink">
            <span className="block font-bold">ভলান্টিয়ার হোন</span>
            <span className="text-[15px] text-muted">ক্যাম্পেইনের দিনে সময় দিন, ক্লাবের কাজে হাত লাগান।</span>
          </Link>
          <Link href="/join#donor" className="rounded-xl bg-sheet p-4 hover:outline hover:outline-ink">
            <span className="block font-bold">রক্তদাতা হিসেবে নাম দিন</span>
            <span className="text-[15px] text-muted">শুধু আপনার সম্মতিতে, যাচাইকৃত শিক্ষার্থীরা প্রয়োজনে কল করবেন।</span>
          </Link>
        </div>
      </section>

      {updates.length > 0 && (
        <section className="grid gap-2">
          <div className="flex items-baseline justify-between">
            <Display as="h2" className="text-2xl">সর্বশেষ আপডেট</Display>
            <Link href="/updates" className="text-[15px] underline underline-offset-4">সব আপডেট</Link>
          </div>
          <ul className="grid divide-y divide-line">{updates.map((u) => <UpdateRow key={u.id} u={u} />)}</ul>
        </section>
      )}

      {done.length > 0 && (
        <section className="grid gap-4">
          <Display as="h2" className="text-2xl">যা করেছি</Display>
          <ul className="grid gap-4 sm:grid-cols-3">
            {done.map((c) => (
              <li key={c.id}>
                <Link href={`/campaigns/${c.slug}`} className="grid gap-2 rounded-xl bg-sheet p-4 hover:outline hover:outline-ink">
                  <span className="font-bold">{c.title}</span>
                  <span className="flex flex-wrap gap-x-5 gap-y-1">
                    {c.results.map((r) => (
                      <span key={r.label}>
                        <span className="font-[family-name:var(--font-display)] text-2xl font-bold text-club">{r.value}</span>{' '}
                        <span className="text-[15px] text-muted">{r.label}</span>
                      </span>
                    ))}
                  </span>
                </Link>
              </li>
            ))}
          </ul>
        </section>
      )}
    </Page>
  )
}
