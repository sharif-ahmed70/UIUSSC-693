export type RegistrationFormStatus = 'idle' | 'error' | 'check_email'

export type RegistrationFormState = {
  status: RegistrationFormStatus
  message?: string
  fieldErrors?: Record<string, string[] | undefined>
}

export type VerificationFormState = {
  status: 'idle' | 'error' | 'otp_sent'
  message?: string
  fieldErrors?: Record<string, string[] | undefined>
}

export const initialRegistrationState: RegistrationFormState = { status: 'idle' }
export const initialVerificationState: VerificationFormState = { status: 'idle' }

export type RegistrationOption = {
  value: string
  label: string
  departmentId?: string | null
  departmentLabel?: string | null
}

export type RegistrationContext = {
  isAuthenticated: boolean
  email: string | null
  emailVerified: boolean
  phone: string | null
  phoneVerified: boolean
  application: {
    id: string
    status: string
    registrationType: 'ui_student' | 'general_member' | 'panel_member'
    phone: string
  } | null
  profile: {
    id: string
    memberCategory: string | null
    accountStatus: string
  } | null
}
