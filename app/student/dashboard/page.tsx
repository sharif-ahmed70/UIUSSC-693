import { redirect } from 'next/navigation'
import StudentDashboard from '@/components/account-dashboard/StudentDashboard'
import { getCommunityDashboardData } from '@/features/account-dashboard/queries'
import { resolveAuthenticatedAccount } from '@/features/account/queries/resolveAuthenticatedAccount'
import { resolveAuthenticatedDestination } from '@/features/account/routing/resolveAuthenticatedDestination'

export const dynamic = 'force-dynamic'

export default async function StudentDashboardPage(){
  const account = await resolveAuthenticatedAccount()

  if(account.journeyState !== 'uiu_student_active'){
    redirect(resolveAuthenticatedDestination(account, '/student/dashboard'))
  }

  const data = await getCommunityDashboardData()
  return (
    <StudentDashboard
      student={{
        name: account.registration.fullName ?? 'UIU Student',
        email: account.authentication.email ?? 'Verified UIU account',
        studentId: account.registration.studentId ?? 'Not available',
        department: account.registration.department ?? 'Not available',
      }}
      data={data}
    />
  )
}
