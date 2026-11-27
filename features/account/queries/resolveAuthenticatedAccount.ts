import 'server-only'

import { getStaffAccessContext } from '@/features/staff/queries/getStaffAccessContext'
import type {
  AccountJourneyState,
  AccountType,
  AuthenticatedAccount,
  EffectiveCapability,
} from '@/features/account/types'
import { canUseSuperAdminEmailException } from '@/lib/auth/superAdminEmailAllowlist'
import { createServerSupabaseClient } from '@/lib/supabase/server'

type RegistrationRow = {
  id: string
  status: string
  registration_type: string | null
  full_name: string
  student_id: string
  department: string
}

type CapabilityRow = {
  permission_key: string
  scope_type: string
  scope_id: string | null
}

type AccountRpcClient = {
  rpc: {
    (
    name: 'get_current_effective_capabilities',
    ): PromiseLike<{ data: CapabilityRow[] | null; error: { code?: string } | null }>
    (
      name: 'is_registration_email_allowed',
      args: { p_email: string },
    ): PromiseLike<{ data: boolean | null; error: { code?: string } | null }>
  }
}

function resolveAccountType(
  registrationType: string | null | undefined,
  profileCategory: string | null | undefined,
  hasProfile: boolean,
): AccountType {
  const value = registrationType ?? profileCategory

  if(value === 'ui_student' || value === 'general_member' || value === 'panel_member') return value
  if(hasProfile) return 'legacy'
  return 'unknown'
}

function resolveJourneyState({
  authenticated,
  emailVerified,
  phoneVerified,
  officialEmail,
  emailLookupFailed,
  registrationLookupFailed,
  registration,
  accountType,
  profileStatus,
  onboardingStatus,
  hasOperationalAssignment,
  hasApprovedDepartment,
}: {
  authenticated: boolean
  emailVerified: boolean
  phoneVerified: boolean
  officialEmail: boolean
  emailLookupFailed: boolean
  registrationLookupFailed: boolean
  registration: RegistrationRow | null
  accountType: AccountType
  profileStatus: string | null
  onboardingStatus: string | null
  hasOperationalAssignment: boolean
  hasApprovedDepartment: boolean
}): AccountJourneyState {
  if(!authenticated) return 'unauthenticated'
  if(registrationLookupFailed || emailLookupFailed) return 'account_state_unavailable'
  if(!officialEmail) return 'email_not_allowed'

  if(registration){
    if(!emailVerified) return 'registration_email_verification'
    if(registration.status === 'pending_verification' && !phoneVerified) return 'registration_phone_verification'
    if(registration.status === 'pending_verification') return 'registration_incomplete'
    if(registration.status === 'pending_panel_approval') return 'panel_approval_pending'
    if(registration.status === 'rejected' || registration.status === 'withdrawn' || registration.status === 'waitlisted'){
      return 'registration_rejected'
    }
    if(
      profileStatus === 'rejected'
      || profileStatus === 'suspended'
      || profileStatus === 'archived'
      || onboardingStatus === 'rejected'
    ){
      return 'access_restricted'
    }

    if(registration.status === 'approved' && accountType === 'ui_student'){
      return profileStatus === null ? 'uiu_student_active' : 'registration_incomplete'
    }

    if(
      registration.status === 'approved'
      && profileStatus === 'approved'
      && onboardingStatus === 'approved'
    ){
      return accountType === 'panel_member' ? 'panel_member_active' : 'general_member_active'
    }

    return 'registration_incomplete'
  }

  if(!profileStatus || onboardingStatus === 'profile_incomplete') return 'legacy_onboarding'
  if(onboardingStatus === 'submitted' || onboardingStatus === 'under_review') return 'legacy_review_pending'

  if(
    profileStatus === 'rejected'
    || profileStatus === 'suspended'
    || profileStatus === 'archived'
    || onboardingStatus === 'rejected'
  ){
    return 'access_restricted'
  }

  if(profileStatus === 'approved' && onboardingStatus === 'approved'){
    return hasOperationalAssignment || hasApprovedDepartment
      ? 'legacy_staff_active'
      : 'approved_without_staff_access'
  }

  return 'legacy_review_pending'
}

export async function resolveAuthenticatedAccount(): Promise<AuthenticatedAccount> {
  const supabase = await createServerSupabaseClient()
  const { data: userData, error: userError } = await supabase.auth.getUser()
  const user = userError ? null : userData.user
  const staffAccess = await getStaffAccessContext({ supabase, user })

  if(!user){
    return {
      journeyState: 'unauthenticated',
      authentication: { status: 'unauthenticated', userId: null, email: null },
      verification: { officialEmail: false, emailVerified: false, phoneVerified: false },
      registration: {
        exists: false,
        lookupStatus: 'available',
        applicationId: null,
        status: null,
        type: null,
        fullName: null,
        studentId: null,
        department: null,
      },
      account_type: 'unknown',
      profile: null,
      positions: [],
      departments: [],
      capabilities: [],
      staffAccess,
    }
  }

  const rpc = supabase as unknown as AccountRpcClient
  const [{ data: registrationData, error: registrationError }, capabilityResult, emailResult] = await Promise.all([
    supabase
      .from('membership_applications')
      .select('id,status,registration_type,full_name,student_id,department')
      .eq('auth_user_id', user.id)
      .not('registration_type', 'is', null)
      .order('submitted_at', { ascending: false })
      .limit(1)
      .maybeSingle<RegistrationRow>(),
    rpc.rpc('get_current_effective_capabilities'),
    rpc.rpc('is_registration_email_allowed', { p_email: user.email ?? '' }),
  ])

  if(registrationError){
    console.error('[account-state] registration lookup failed', { code: registrationError.code })
  }

  if(capabilityResult.error){
    console.error('[account-state] capability lookup failed', { code: capabilityResult.error.code ?? 'unknown' })
  }

  if(emailResult.error){
    console.error('[account-state] official email lookup failed', { code: emailResult.error.code ?? 'unknown' })
  }

  const registration = registrationError ? null : registrationData
  const registrationType = registration?.registration_type === 'ui_student'
    || registration?.registration_type === 'general_member'
    || registration?.registration_type === 'panel_member'
    ? registration.registration_type
    : null
  const accountType = resolveAccountType(
    registrationType,
    staffAccess.profile?.memberCategory,
    Boolean(staffAccess.profile),
  )
  const hasSuperAdminEmailException = canUseSuperAdminEmailException({
    email: user.email,
    platformRoles: staffAccess.platformRoles,
    profileStatus: staffAccess.profile?.accountStatus,
    onboardingStatus: staffAccess.profile?.onboardingStatus,
  })
  const officialEmail = emailResult.data === true || hasSuperAdminEmailException
  const capabilities: EffectiveCapability[] = (capabilityResult.data ?? [])
    .filter((capability) => capability.scope_type === 'global' || capability.scope_type === 'department')
    .map((capability) => ({
      permissionKey: capability.permission_key,
      scopeType: capability.scope_type as EffectiveCapability['scopeType'],
      scopeId: capability.scope_id,
    }))
  const departments = [...staffAccess.approvedMemberships, ...staffAccess.pendingMemberships]
  const journeyState = resolveJourneyState({
    authenticated: true,
    emailVerified: Boolean(user.email_confirmed_at),
    phoneVerified: Boolean(user.phone_confirmed_at),
    officialEmail,
    emailLookupFailed: Boolean(emailResult.error),
    registrationLookupFailed: Boolean(registrationError),
    registration,
    accountType,
    profileStatus: staffAccess.profile?.accountStatus ?? null,
    onboardingStatus: staffAccess.profile?.onboardingStatus ?? null,
    hasOperationalAssignment: staffAccess.platformRoles.includes('super_admin') || staffAccess.clubPositions.length > 0,
    hasApprovedDepartment: staffAccess.approvedMemberships.length > 0,
  })

  return {
    journeyState,
    authentication: {
      status: 'authenticated',
      userId: user.id,
      email: user.email ?? null,
    },
    verification: {
      officialEmail,
      emailVerified: Boolean(user.email_confirmed_at),
      phoneVerified: Boolean(user.phone_confirmed_at),
    },
    registration: {
      exists: Boolean(registration),
      lookupStatus: registrationError ? 'unavailable' : 'available',
      applicationId: registration?.id ?? null,
      status: registration?.status ?? null,
      type: registrationType,
      fullName: registration?.full_name ?? null,
      studentId: registration?.student_id ?? null,
      department: registration?.department ?? null,
    },
    account_type: accountType,
    profile: staffAccess.profile
      ? {
          id: staffAccess.profile.id,
          memberCategory: staffAccess.profile.memberCategory,
          accountStatus: staffAccess.profile.accountStatus,
          onboardingStatus: staffAccess.profile.onboardingStatus,
        }
      : null,
    positions: staffAccess.clubPositions,
    departments,
    capabilities,
    staffAccess,
  }
}



