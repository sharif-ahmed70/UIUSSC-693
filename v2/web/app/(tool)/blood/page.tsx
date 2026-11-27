import Link from 'next/link'
import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'
import type { MyStatus, Snapshot } from '@/lib/blood/types'
import { Notice } from '@/components/ui'
import { bn } from '@/lib/blood/text'
import { TeamHours } from '@/components/TeamHours'
import { getSettings } from '@/lib/content'
import { signOut } from '../login/actions'
import { VerifyForm } from './VerifyForm'
import { BloodClosed } from './BloodClosed'
import { bloodServiceOpen } from '@/lib/blood/service'

export const dynamic = 'force-dynamic'

const steps = [
  'হাসপাতাল যে গ্রুপ চেয়েছে, কত ব্যাগ, কোন হাসপাতাল আর কখন লাগবে, এটুকু দিন।',
  'হাসপাতালের এলাকায় যেতে রাজি এমন ডোনারদের কার্ড আসবে, প্রথমে তিনজন।',
  'একটি করে নম্বর খুলে নিজে কল করুন, তারপর এক ট্যাপে জানান কী হলো।',
  'কাউকে না পেলে যেকোনো সময় "সাহায্য চাই" চাপুন। ব্লাড টিম আপনার আপডেট দেখে কাজ শুরু করবে।',
]

export default async function BloodHome() {
  const supabase = await supabaseServer()
  const { data: { user } } = await supabase.auth.getUser()

  if (!(await bloodServiceOpen())) {
    // A request opened before the switch was turned off can still be finished.
    if (user) {
      const last = await rpc<Snapshot | null>('get_my_request', { p_request_id: null })
      if (last.ok && last.data?.request.status === 'open') redirect('/blood/request')
    }
    return <BloodClosed />
  }

  if (!user) {
    return (
      <section className="grid gap-6">
        <div className="grid gap-2">
          <h1 className="text-3xl font-bold">রক্ত দরকার?</h1>
          <p className="text-muted">
            চলতি UIU শিক্ষার্থীরা এখানে নিজেরাই রক্তদাতা খুঁজে কল করতে পারেন। আমরা জরুরি চিকিৎসা সেবা নই।
            রক্ত দেওয়া যাবে কি না, সেটা হাসপাতাল বা ব্লাড ব্যাংক ঠিক করে।
          </p>
        </div>
        <ol className="grid gap-3">
          {steps.map((s, i) => (
            <li key={s} className="flex gap-3">
              <span className="grid h-7 w-7 shrink-0 place-items-center rounded-full bg-ink text-sm font-bold text-white">{bn(i + 1)}</span>
              <span>{s}</span>
            </li>
          ))}
        </ol>
        <Link href="/login?next=/blood" className="grid min-h-12 place-items-center rounded-lg bg-blood font-semibold text-white">
          UIU ইমেইল দিয়ে শুরু করুন
        </Link>
      </section>
    )
  }

  const status = await rpc<MyStatus>('my_status')
  const me = status.ok ? status.data : null

  if (me?.suspended) {
    return <Notice tone="blood">আপনার অ্যাকাউন্ট এখন স্থগিত আছে। প্রশ্ন থাকলে ক্লাবের ব্লাড টিমের সঙ্গে যোগাযোগ করুন।</Notice>
  }

  if (!me?.verified && me?.student_email === false) {
    const site = await getSettings()
    return (
      <section className="grid gap-5">
        <h1 className="text-2xl font-bold">UIU ইমেইল দিয়ে লগইন করুন</h1>
        <div className="grid gap-3 rounded-xl bg-sheet p-5 text-[15px]">
          <p>
            আপনি লগইন করেছেন <span className="break-all text-ink">{user.email}</span> দিয়ে। নিজে ডোনার খুঁজতে
            বিভাগের UIU ইমেইল লাগবে, যেমন <span className="whitespace-nowrap">…@bscse.uiu.ac.bd</span>,{' '}
            <span className="whitespace-nowrap">…@bba.uiu.ac.bd</span> বা <span className="whitespace-nowrap">…@bseee.uiu.ac.bd</span>।
          </p>
          <form action={signOut}>
            <input type="hidden" name="next" value="/blood" />
            <button type="submit" className="min-h-12 w-full rounded-lg bg-blood font-semibold text-white">
              লগআউট করে UIU ইমেইল দিন
            </button>
          </form>
          <p className="text-muted">
            UIU ইমেইল কাজ না করলে বা এখনই রক্ত দরকার হলে ব্লাড টিমকে সরাসরি জানান। আইডি কার্ড দেখে টিম যাচাই করে দিতে পারে।
          </p>
          {site.contact_phone && (
            <a href={`tel:${site.contact_phone.replace(/[^0-9+]/g, '')}`}
              className="flex min-h-12 flex-wrap items-center justify-center gap-x-1.5 rounded-lg border border-line px-4 font-semibold tabular">
              ক্লাবে কল করুন: {site.contact_phone}
            </a>
          )}
          {site.contact_email && (
            <a href={`mailto:${site.contact_email}`} className="break-all text-ink underline underline-offset-4">
              ইমেইল: {site.contact_email}
            </a>
          )}
        </div>
        <TeamHours always />
      </section>
    )
  }

  if (!me?.verified) {
    return (
      <section className="grid gap-5">
        <h1 className="text-2xl font-bold">একবার যাচাই করুন</h1>
        <div className="rounded-xl bg-sheet p-5">
          <VerifyForm email={user.email ?? ''} />
        </div>
        <SignOut />
      </section>
    )
  }

  const last = await rpc<Snapshot | null>('get_my_request', { p_request_id: null })
  if (last.ok && last.data?.request.status === 'open') redirect('/blood/request')

  return (
    <section className="grid gap-6">
      <div className="grid gap-2">
        <h1 className="text-3xl font-bold">রক্ত দরকার?</h1>
        <p className="text-muted">আপনি যাচাইকৃত। নতুন রিকোয়েস্ট দিলে সঙ্গে সঙ্গে ডোনারের কার্ড দেখাবে।</p>
      </div>
      <Link href="/blood/new" className="grid min-h-14 place-items-center rounded-lg bg-blood text-lg font-semibold text-white">
        নতুন রিকোয়েস্ট দিন
      </Link>
      {last.ok && last.data && (
        <p className="text-[15px] text-muted">
          শেষ রিকোয়েস্ট {last.data.request.ref}: {last.data.request.status === 'fulfilled' ? 'রক্ত পাওয়া গেছে' : 'বন্ধ'}
        </p>
      )}
      <TeamHours />
      <div className="flex flex-wrap items-center gap-4">
        {me.roles.some((r) => r === 'blood_coordinator' || r === 'site_admin') && (
          <Link href="/coordinator" className="font-semibold underline underline-offset-4">কো-অর্ডিনেটর পাতা</Link>
        )}
        <SignOut />
      </div>
    </section>
  )
}

function SignOut() {
  return (
    <form action={signOut}>
      <button className="text-muted underline underline-offset-4" type="submit">লগআউট</button>
    </form>
  )
}
