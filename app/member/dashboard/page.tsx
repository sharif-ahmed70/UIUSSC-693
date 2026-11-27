import { redirect } from 'next/navigation'
import MemberDashboard from '@/components/account-dashboard/MemberDashboard'
import { getMemberDashboardData } from '@/features/account-dashboard/queries'
import { resolveAuthenticatedAccount } from '@/features/account/queries/resolveAuthenticatedAccount'
import { resolveAuthenticatedDestination } from '@/features/account/routing/resolveAuthenticatedDestination'

export const dynamic = 'force-dynamic'

export default async function MemberDashboardPage(){
  const account = await resolveAuthenticatedAccount()
  const canUseMemberDashboard = account.journeyState === 'general_member_active'
    || account.journeyState === 'approved_without_staff_access'

  if(!canUseMemberDashboard || !account.staffAccess.profile){
    redirect(resolveAuthenticatedDestination(account, '/member/dashboard'))
  }

  const profile = account.staffAccess.profile
  const data = await getMemberDashboardData(profile.joinedAt)
  return (
    <MemberDashboard
      member={{
        name: profile.fullName,
        email: profile.email,
        studentId: profile.studentId,
        department: profile.academicDepartment,
        profilePhotoUrl: profile.profilePhotoUrl,
        joinedAt: profile.joinedAt,
      }}
      data={data}
    />
  )
}
