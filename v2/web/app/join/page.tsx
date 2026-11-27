import type { Metadata } from 'next'
import Link from 'next/link'
import { campaignStatus, getCampaigns, getSettings } from '@/lib/content'
import { Display, Page } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'যুক্ত হোন' }

export default async function JoinPage() {
  const [s, campaigns] = await Promise.all([getSettings(), getCampaigns()])
  const running = campaigns.filter((c) => campaignStatus(c) === 'running')
  return (
    <Page>
      <Display className="text-3xl sm:text-4xl">যুক্ত হোন</Display>

      <section className="grid gap-3">
        <Display as="h2" className="text-2xl">চলমান ক্যাম্পেইনে অংশ নিন</Display>
        {running.length === 0 ? <p className="text-muted">এই মুহূর্তে কোনো ক্যাম্পেইন চলছে না। আপডেট পাতায় চোখ রাখুন।</p> : (
          <ul className="grid gap-2">
            {running.map((c) => (
              <li key={c.id}><Link href={`/campaigns/${c.slug}`} className="font-semibold underline underline-offset-4">{c.title}</Link></li>
            ))}
          </ul>
        )}
      </section>

      <section className="grid gap-3">
        <Display as="h2" className="text-2xl">ভলান্টিয়ার হোন</Display>
        <p className="prose-bn">ক্যাম্পেইনের দিনে সংগ্রহ, বাছাই আর বিতরণে সময় দিন। আগে অভিজ্ঞতা লাগবে না।</p>
        {s.volunteer_form_url
          ? <a href={s.volunteer_form_url} rel="noopener" className="justify-self-start rounded-lg bg-club px-5 py-3 font-semibold text-white">ভলান্টিয়ার ফর্ম</a>
          : <p className="text-muted">নিচের ঠিকানায় যোগাযোগ করুন।</p>}
      </section>

      <section id="donor" className="grid gap-3">
        <Display as="h2" className="text-2xl">রক্তদাতা হিসেবে নাম দিন</Display>
        <p className="prose-bn">
          আপনি সম্মতি দিলে শুধু যাচাইকৃত UIU শিক্ষার্থীরা রক্তের প্রয়োজনে একবারে একজন করে আপনার নম্বর দেখতে পাবেন।
          যেকোনো সময় বিরতি নিতে বা নাম মুছে ফেলতে পারবেন।
        </p>
        {s.donor_form_url
          ? <a href={s.donor_form_url} rel="noopener" className="justify-self-start rounded-lg bg-blood px-5 py-3 font-semibold text-white">রক্তদাতা ফর্ম</a>
          : <p className="text-muted">ব্লাড টিমের সঙ্গে নিচের ঠিকানায় যোগাযোগ করুন।</p>}
      </section>

      <section className="grid gap-2 rounded-xl bg-sheet p-5">
        <Display as="h2" className="text-2xl">যোগাযোগ</Display>
        {s.office && <p>{s.office}</p>}
        {s.contact_email && <p>ইমেইল: <a href={`mailto:${s.contact_email}`} className="underline underline-offset-4">{s.contact_email}</a></p>}
        {s.contact_phone && <p className="tabular">ফোন: {s.contact_phone}</p>}
        {s.facebook_url && <p><a href={s.facebook_url} rel="noopener" className="underline underline-offset-4">Facebook পেজ</a></p>}
      </section>
    </Page>
  )
}
