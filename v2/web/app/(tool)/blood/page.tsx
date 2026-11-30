import Link from 'next/link'
import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'
import type { MyStatus, Snapshot } from '@/lib/blood/types'
import { Notice } from '@/components/ui'
import { num } from '@/lib/blood/text'
import { TeamHours } from '@/components/TeamHours'
import { getSettings } from '@/lib/content'
import { signOut } from '../login/actions'
import { VerifyForm } from './VerifyForm'
import { BloodClosed } from './BloodClosed'
import { bloodServiceOpen } from '@/lib/blood/service'

export const dynamic = 'force-dynamic'

const steps = [
  'Enter the blood group the hospital asked for, how many bags, which hospital and when.',
  'You get cards for donors willing to travel to that area, three at first.',
  'Open one number at a time, call yourself, then tell us how it went in one tap.',
  'If you can’t find anyone, press "Get help" at any time. The blood team will pick it up from your updates.',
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
          <h1 className="text-3xl font-bold">Need blood?</h1>
          <p className="text-muted">
            Current UIU students can find and call blood donors here themselves. We are not an emergency medical service.
            Whether someone can donate is decided by the hospital or blood bank.
          </p>
        </div>
        <ol className="grid gap-3">
          {steps.map((s, i) => (
            <li key={s} className="flex gap-3">
              <span className="grid h-7 w-7 shrink-0 place-items-center rounded-full bg-ink text-sm font-bold text-white">{num(i + 1)}</span>
              <span>{s}</span>
            </li>
          ))}
        </ol>
        <Link href="/login?next=/blood" className="grid min-h-12 place-items-center rounded-lg bg-blood font-semibold text-white">
          Start with your UIU email
        </Link>
      </section>
    )
  }

  const status = await rpc<MyStatus>('my_status')
  const me = status.ok ? status.data : null

  if (me?.suspended) {
    return <Notice tone="blood">Your account is suspended right now. If you have questions, contact the club’s blood team.</Notice>
  }

  if (!me?.verified && me?.student_email === false) {
    const site = await getSettings()
    return (
      <section className="grid gap-5">
        <h1 className="text-2xl font-bold">Log in with your UIU email</h1>
        <div className="grid gap-3 rounded-xl bg-sheet p-5 text-[15px]">
          <p>
            You are logged in as <span className="break-all text-ink">{user.email}</span>. To find donors yourself you need
            your department’s UIU email, such as <span className="whitespace-nowrap">…@bscse.uiu.ac.bd</span>,{' '}
            <span className="whitespace-nowrap">…@bba.uiu.ac.bd</span> or <span className="whitespace-nowrap">…@bseee.uiu.ac.bd</span>.
          </p>
          <form action={signOut}>
            <input type="hidden" name="next" value="/blood" />
            <button type="submit" className="min-h-12 w-full rounded-lg bg-blood font-semibold text-white">
              Log out and use your UIU email
            </button>
          </form>
          <p className="text-muted">
            If your UIU email doesn’t work, or you need blood right now, contact the blood team directly. They can verify you from your ID card.
          </p>
          {site.contact_phone && (
            <a href={`tel:${site.contact_phone.replace(/[^0-9+]/g, '')}`}
              className="flex min-h-12 flex-wrap items-center justify-center gap-x-1.5 rounded-lg border border-line px-4 font-semibold tabular">
              Call the club: {site.contact_phone}
            </a>
          )}
          {site.contact_email && (
            <a href={`mailto:${site.contact_email}`} className="break-all text-ink underline underline-offset-4">
              Email: {site.contact_email}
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
        <h1 className="text-2xl font-bold">Verify once</h1>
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
        <h1 className="text-3xl font-bold">Need blood?</h1>
        <p className="text-muted">You are verified. Start a request and donor cards appear straight away.</p>
      </div>
      <Link href="/blood/new" className="grid min-h-14 place-items-center rounded-lg bg-blood text-lg font-semibold text-white">
        Start a new request
      </Link>
      {last.ok && last.data && (
        <p className="text-[15px] text-muted">
          Last request {last.data.request.ref}: {last.data.request.status === 'fulfilled' ? 'blood arranged' : 'closed'}
        </p>
      )}
      <TeamHours />
      <div className="flex flex-wrap items-center gap-4">
        {me.roles.some((r) => r === 'blood_coordinator' || r === 'site_admin') && (
          <Link href="/coordinator" className="font-semibold underline underline-offset-4">Coordinator page</Link>
        )}
        <SignOut />
      </div>
    </section>
  )
}

function SignOut() {
  return (
    <form action={signOut}>
      <button className="text-muted underline underline-offset-4" type="submit">Log out</button>
    </form>
  )
}
