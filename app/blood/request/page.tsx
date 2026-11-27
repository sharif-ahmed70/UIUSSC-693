import { redirect } from 'next/navigation'
import MyBloodRequestsPanel from '@/components/blood/MyBloodRequestsPanel'
import PublicBloodRequestForm from '@/components/blood/PublicBloodRequestForm'
import { resolveAuthenticatedAccount } from '@/features/account/queries/resolveAuthenticatedAccount'
import { resolveAuthenticatedDestination } from '@/features/account/routing/resolveAuthenticatedDestination'
import { getMyBloodRequests } from '@/features/blood/queries'

const eligibleStates = new Set(['uiu_student_active', 'general_member_active', 'panel_member_active'])

export default async function BloodRequestPage(){
  const account = await resolveAuthenticatedAccount()

  if (!eligibleStates.has(account.journeyState)) {
    redirect(resolveAuthenticatedDestination(account, '/blood/request'))
  }

  const requests = await getMyBloodRequests()

  return (
    <main className="bg-uiussc-ivory py-12">
      <div className="container max-w-6xl">
        <p className="text-sm font-extrabold uppercase tracking-[0.18em] text-uiussc-green">UIUSSC Blood Support</p>
        <h1 className="mt-3 text-4xl font-extrabold text-uiussc-navy">Request blood support</h1>
        <p className="mt-4 max-w-2xl leading-7 text-slate-600">
          Submit a request using your verified UIU account for Blood Department review. This is not an emergency medical service; contact hospital and emergency channels first for urgent care.
        </p>
        <div className="mt-8 grid gap-8 lg:grid-cols-[minmax(0,0.9fr)_minmax(0,1.1fr)] lg:items-start">
          <PublicBloodRequestForm />
          <MyBloodRequestsPanel requests={requests} />
        </div>
      </div>
    </main>
  )
}

