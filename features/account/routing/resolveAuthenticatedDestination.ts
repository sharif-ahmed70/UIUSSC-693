import type { AuthenticatedAccount } from '@/features/account/types'
import { resolveStaffDestination } from '@/features/staff/routing/resolveStaffDestination'

export const memberDashboardPath = '/member/dashboard'
export const studentDashboardPath = '/student/dashboard'

const registrationStates = new Set([
  'registration_email_verification',
  'registration_phone_verification',
  'registration_rejected',
  'registration_incomplete',
])

function isAllowedMemberPath(path: string){
  return path === memberDashboardPath
    || path.startsWith('/member/')
    || path === '/blood/request'
}

function isAllowedStudentPath(path: string){
  return path === studentDashboardPath
    || path.startsWith('/student/')
    || path === '/events'
    || path.startsWith('/events/')
    || path === '/notices'
    || path === '/gallery'
    || path === '/blood/request'
}

function isAllowedStaffPath(path: string){
  return path === '/staff'
    || path.startsWith('/staff/')
    || path === '/admin'
    || path.startsWith('/admin/')
    || path === '/notifications'
    || path.startsWith('/notifications/')
    || path === '/blood/request'
}

export function resolveAuthenticatedDestination(
  account: AuthenticatedAccount,
  requestedPath = '/staff',
): string {
  if(account.authentication.status === 'unauthenticated'){
    return `/login?next=${encodeURIComponent(requestedPath)}`
  }

  if(registrationStates.has(account.journeyState)) return '/register'
  if(account.journeyState === 'account_state_unavailable') return '/staff/access-status'
  if(account.journeyState === 'email_not_allowed') return '/auth/invalid-account'

  if(account.journeyState === 'panel_approval_pending') return '/panel/pending'

  if(account.journeyState === 'uiu_student_active'){
    return isAllowedStudentPath(requestedPath) ? requestedPath : studentDashboardPath
  }

  if(account.journeyState === 'general_member_active'){
    return isAllowedMemberPath(requestedPath) ? requestedPath : memberDashboardPath
  }

  if(account.journeyState === 'panel_member_active'){
    return isAllowedStaffPath(requestedPath) ? requestedPath : '/staff'
  }

  if(account.journeyState === 'legacy_staff_active'){
    return isAllowedStaffPath(requestedPath) ? requestedPath : '/staff'
  }

  if(account.journeyState === 'legacy_onboarding') return '/staff/onboarding'
  if(account.journeyState === 'legacy_review_pending') return '/staff/pending'
  if(account.journeyState === 'access_restricted') return '/staff/access-status'
  if(account.journeyState === 'approved_without_staff_access'){
    return isAllowedMemberPath(requestedPath) ? requestedPath : memberDashboardPath
  }

  return resolveStaffDestination(account.staffAccess, requestedPath)
}
