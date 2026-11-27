// Super admin emails come from the SUPER_ADMIN_EMAILS environment variable (comma separated),
// never from source code: this repository is public.
const SUPER_ADMIN_EMAIL_ALLOWLIST = new Set(
  (process.env.SUPER_ADMIN_EMAILS ?? '')
    .split(',')
    .map((email) => email.trim().toLowerCase())
    .filter(Boolean),
)

type SuperAdminEmailExceptionInput = {
  email: string | null | undefined
  platformRoles: readonly string[]
  profileStatus: string | null | undefined
  onboardingStatus: string | null | undefined
}

export function isApprovedSuperAdminEmail(email: string | null | undefined){
  return SUPER_ADMIN_EMAIL_ALLOWLIST.has(email?.trim().toLowerCase() ?? '')
}

export function canUseSuperAdminEmailException({
  email,
  platformRoles,
  profileStatus,
  onboardingStatus,
}: SuperAdminEmailExceptionInput){
  return isApprovedSuperAdminEmail(email)
    && platformRoles.includes('super_admin')
    && profileStatus === 'approved'
    && onboardingStatus === 'approved'
}

