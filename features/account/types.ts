import type { StaffAccessContext, StaffClubPosition, StaffMembership } from '@/features/staff/types'

export type AccountJourneyState =
  | 'unauthenticated'
  | 'registration_email_verification'
  | 'registration_phone_verification'
  | 'panel_approval_pending'
  | 'uiu_student_active'
  | 'general_member_active'
  | 'panel_member_active'
  | 'registration_rejected'
  | 'registration_incomplete'
  | 'email_not_allowed'
  | 'account_state_unavailable'
  | 'legacy_onboarding'
  | 'legacy_review_pending'
  | 'legacy_staff_active'
  | 'approved_without_staff_access'
  | 'access_restricted'

export type AccountType = 'ui_student' | 'general_member' | 'panel_member' | 'legacy' | 'unknown'

export type EffectiveCapability = {
  permissionKey: string
  scopeType: 'global' | 'department'
  scopeId: string | null
}

export type AuthenticatedAccount = {
  journeyState: AccountJourneyState
  authentication: {
    status: 'authenticated' | 'unauthenticated'
    userId: string | null
    email: string | null
  }
  verification: {
    officialEmail: boolean
    emailVerified: boolean
    phoneVerified: boolean
  }
  registration: {
    exists: boolean
    lookupStatus: 'available' | 'unavailable'
    applicationId: string | null
    status: string | null
    type: 'ui_student' | 'general_member' | 'panel_member' | null
    fullName: string | null
    studentId: string | null
    department: string | null
  }
  account_type: AccountType
  profile: {
    id: string
    memberCategory: 'general_member' | 'panel_member' | null
    accountStatus: string
    onboardingStatus: string
  } | null
  positions: StaffClubPosition[]
  departments: StaffMembership[]
  capabilities: EffectiveCapability[]
  staffAccess: StaffAccessContext
}
