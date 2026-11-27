import { redirect } from 'next/navigation'
import Link from 'next/link'
import { resolveAuthenticatedAccount } from '@/features/account/queries/resolveAuthenticatedAccount'
import { resolveAuthenticatedDestination } from '@/features/account/routing/resolveAuthenticatedDestination'

export const dynamic = 'force-dynamic'

export default async function PanelPendingPage(){
  const account = await resolveAuthenticatedAccount()

  if(account.journeyState !== 'panel_approval_pending'){
    redirect(resolveAuthenticatedDestination(account, '/panel/pending'))
  }

  return (
    <main className="bg-uiussc-ivory py-12">
      <div className="mx-auto max-w-3xl px-4 sm:px-6">
        <section className="rounded-lg border border-amber-200 bg-white p-6 shadow-xl shadow-slate-900/5 sm:p-8">
          <p className="text-xs font-bold uppercase text-amber-700">Panel approval pending</p>
          <h1 className="mt-3 text-3xl font-extrabold text-uiussc-navy">Your panel request is under review</h1>
          <p className="mt-4 leading-7 text-slate-600">Your official UIU email and phone are verified. Operational access will remain unavailable until an authorized reviewer approves the requested position and department assignment.</p>
          <div className="mt-6 flex flex-wrap gap-3">
            <Link href="/events" className="rounded-md bg-uiussc-navy px-5 py-2.5 text-sm font-bold text-white">Browse events</Link>
            <Link href="/" className="rounded-md border border-slate-200 px-5 py-2.5 text-sm font-bold text-uiussc-navy">Return home</Link>
          </div>
        </section>
      </div>
    </main>
  )
}
