import type { ReactNode } from 'react'
import { headers } from 'next/headers'
import { redirect } from 'next/navigation'
import StaffShell from '@/components/staff/StaffShell'
import { resolveAuthenticatedAccount } from '@/features/account/queries/resolveAuthenticatedAccount'
import { resolveAuthenticatedDestination } from '@/features/account/routing/resolveAuthenticatedDestination'

export const dynamic = 'force-dynamic'

const openStaffStates = ['/staff/onboarding', '/staff/pending', '/staff/no-access', '/staff/access-status']

export default async function StaffLayout({ children }: { children: ReactNode }){
  const headerStore = await headers()
  const pathname = headerStore.get('x-uiussc-pathname') ?? '/staff'
  const account = await resolveAuthenticatedAccount()
  const access = account.staffAccess

  if (!access.userId) {
    redirect(`/login?next=${encodeURIComponent(pathname)}`)
  }

  const isOpenState = openStaffStates.some((path) => pathname === path || pathname.startsWith(`${path}/`))
  const expectedDestination = resolveAuthenticatedDestination(account, pathname)

  if (expectedDestination !== pathname) {
    redirect(expectedDestination)
  }

  if (isOpenState) {
    return children
  }

  return <StaffShell access={access}>{children}</StaffShell>
}
