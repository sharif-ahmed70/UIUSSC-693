'use server'

import { randomUUID } from 'crypto'
import { headers } from 'next/headers'
import { redirect } from 'next/navigation'
import { getSupabasePublicEnv } from '@/lib/supabase/env'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import {
  normalizeRegistrationPhone,
  normalizeRegistrationStudentId,
  phoneOtpSchema,
  registrationSchema,
} from './schemas'
import type { RegistrationFormState, VerificationFormState } from './types'

type RpcResult<T> = PromiseLike<{ data: T | null; error: { code?: string; message: string } | null }>
type RegistrationRpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => RpcResult<unknown>
}

function value(formData: FormData, key: string){
  const entry = formData.get(key)
  return typeof entry === 'string' ? entry : ''
}

function safeRegistrationError(error: { code?: string; message?: string } | null | undefined){
  const message = error?.message?.toLowerCase() ?? ''

  if(error?.code === '23505' || message.includes('already registered') || message.includes('duplicate')){
    return 'This email or Student ID is already registered.'
  }

  if(message.includes('official uiu email')){
    return 'Use an approved official UIU email address.'
  }

  if(message.includes('rate limit')){
    return 'Too many attempts. Please wait before trying again.'
  }

  return 'Registration could not be completed right now. Please review your information and try again.'
}

async function getApplicationOrigin(){
  const requestHeaders = await headers()
  const explicitOrigin = requestHeaders.get('origin')

  if(explicitOrigin){
    const parsed = new URL(explicitOrigin)
    if(parsed.protocol === 'https:' || parsed.hostname === 'localhost' || parsed.hostname === '127.0.0.1'){
      return parsed.origin
    }
  }

  const forwardedHost = requestHeaders.get('x-forwarded-host') ?? requestHeaders.get('host')
  const forwardedProto = requestHeaders.get('x-forwarded-proto') ?? 'https'
  if(forwardedHost){
    return `${forwardedProto}://${forwardedHost}`
  }

  return 'http://localhost:3000'
}

export async function registerMemberAction(
  _previousState: RegistrationFormState,
  formData: FormData,
): Promise<RegistrationFormState> {
  const parsed = registrationSchema.safeParse({
    fullName: value(formData, 'fullName'),
    email: value(formData, 'email'),
    phone: normalizeRegistrationPhone(value(formData, 'phone')),
    studentId: normalizeRegistrationStudentId(value(formData, 'studentId')),
    academicDepartment: value(formData, 'academicDepartment'),
    program: value(formData, 'program'),
    batch: value(formData, 'batch'),
    password: value(formData, 'password'),
    confirmPassword: value(formData, 'confirmPassword'),
    registrationType: value(formData, 'registrationType'),
    priorMembershipStatus: value(formData, 'priorMembershipStatus'),
    requestedPositionId: value(formData, 'requestedPositionId'),
    requestedDepartmentId: value(formData, 'requestedDepartmentId'),
    consent: value(formData, 'consent'),
    website: value(formData, 'website'),
  })

  if(!parsed.success){
    return {
      status: 'error',
      message: 'Review the highlighted registration fields.',
      fieldErrors: parsed.error.flatten().fieldErrors,
    }
  }

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RegistrationRpcClient
  const { data: allowed, error: domainError } = await rpc.rpc('is_registration_email_allowed', {
    p_email: parsed.data.email,
  })

  if(domainError || allowed !== true){
    return {
      status: 'error',
      message: 'Use an approved official UIU email address.',
      fieldErrors: { email: ['Only approved UIU email domains can register.'] },
    }
  }

  const origin = await getApplicationOrigin()
  const { error } = await supabase.auth.signUp({
    email: parsed.data.email,
    password: parsed.data.password,
    options: {
      emailRedirectTo: `${origin}/auth/callback?next=/register`,
      data: {
        uiussc_registration_version: '1',
        full_name: parsed.data.fullName,
        phone: parsed.data.phone,
        student_id: parsed.data.studentId,
        academic_department: parsed.data.academicDepartment,
        program: parsed.data.program,
        batch: parsed.data.batch,
        registration_type: parsed.data.registrationType,
        prior_membership_status: parsed.data.priorMembershipStatus,
        requested_position_id: parsed.data.registrationType === 'panel_member' ? parsed.data.requestedPositionId : '',
        requested_department_id: parsed.data.registrationType === 'panel_member' ? parsed.data.requestedDepartmentId : '',
      },
    },
  })

  if(error){
    console.warn('UIUSSC registration signup failed', { code: error.code })
    return { status: 'error', message: safeRegistrationError(error) }
  }

  return {
    status: 'check_email',
    message: 'Check your official UIU email and open the verification link to continue phone verification.',
  }
}

export async function sendPhoneVerificationAction(
  _previousState: VerificationFormState,
  _formData: FormData,
): Promise<VerificationFormState> {
  const supabase = await createServerSupabaseClient()
  const { data: userData } = await supabase.auth.getUser()
  const user = userData.user

  if(!user || !user.email_confirmed_at){
    return { status: 'error', message: 'Verify your official UIU email before requesting a phone code.' }
  }

  const { data: application } = await supabase
    .from('membership_applications')
    .select('phone,registration_type')
    .eq('auth_user_id', user.id)
    .not('registration_type', 'is', null)
    .order('submitted_at', { ascending: false })
    .limit(1)
    .maybeSingle()

  if(!application?.phone){
    return { status: 'error', message: 'Registration details could not be found.' }
  }

  if(user.phone_confirmed_at && user.phone === application.phone){
    return { status: 'otp_sent', message: 'Your phone is already verified. Complete your registration below.' }
  }

  const { error } = await supabase.auth.updateUser({ phone: application.phone })

  if(error){
    console.warn('UIUSSC phone verification request failed', { code: error.code })
    return {
      status: 'error',
      message: error.message.toLowerCase().includes('provider')
        ? 'Phone verification is temporarily unavailable. Please contact UIUSSC support.'
        : 'The verification code could not be sent. Please wait and try again.',
    }
  }

  return { status: 'otp_sent', message: 'A 6-digit verification code was sent to your phone.' }
}

function validateProfilePhoto(entry: FormDataEntryValue | null){
  if(!(entry instanceof File) || entry.size === 0) return { file: null, error: null }

  const allowedTypes = new Map([
    ['image/jpeg', 'jpg'],
    ['image/png', 'png'],
    ['image/webp', 'webp'],
  ])
  const extension = allowedTypes.get(entry.type)

  if(!extension) return { file: null, error: 'Use a JPG, PNG, or WebP profile picture.' }
  if(entry.size > 2 * 1024 * 1024) return { file: null, error: 'Profile picture must be 2 MB or smaller.' }

  return { file: entry, extension, error: null }
}

export async function completeRegistrationAction(
  _previousState: VerificationFormState,
  formData: FormData,
): Promise<VerificationFormState> {
  const supabase = await createServerSupabaseClient()
  let { data: userData } = await supabase.auth.getUser()
  let user = userData.user

  if(!user || !user.email_confirmed_at){
    return { status: 'error', message: 'Your verified registration session has expired. Sign in and continue.' }
  }

  const { data: application } = await supabase
    .from('membership_applications')
    .select('phone,registration_type')
    .eq('auth_user_id', user.id)
    .not('registration_type', 'is', null)
    .order('submitted_at', { ascending: false })
    .limit(1)
    .maybeSingle()

  if(!application?.phone){
    return { status: 'error', message: 'Registration details could not be found.' }
  }

  if(!user.phone_confirmed_at || user.phone !== application.phone){
    const parsedOtp = phoneOtpSchema.safeParse({ token: value(formData, 'token') })
    if(!parsedOtp.success){
      return {
        status: 'error',
        message: 'Enter the phone verification code.',
        fieldErrors: parsedOtp.error.flatten().fieldErrors,
      }
    }

    const { error: verifyError } = await supabase.auth.verifyOtp({
      phone: application.phone,
      token: parsedOtp.data.token,
      type: 'phone_change',
    })

    if(verifyError){
      return { status: 'error', message: 'The phone verification code is invalid or expired.' }
    }

    ;({ data: userData } = await supabase.auth.getUser())
    user = userData.user
  }

  if(!user?.phone_confirmed_at || user.phone !== application.phone){
    return { status: 'error', message: 'Phone verification was not confirmed. Request a new code and try again.' }
  }

  const rawPhoto = formData.get('profilePhoto')
  if(application.registration_type === 'ui_student' && rawPhoto instanceof File && rawPhoto.size > 0){
    return { status: 'error', message: 'Profile pictures are available after club membership activation.' }
  }

  const photo = validateProfilePhoto(rawPhoto)
  if(photo.error){
    return { status: 'error', message: photo.error, fieldErrors: { profilePhoto: [photo.error] } }
  }

  let uploadedPath: string | null = null
  let publicPhotoUrl: string | null = null

  if(photo.file && photo.extension){
    uploadedPath = `${user.id}/${randomUUID()}.${photo.extension}`
    const { error: uploadError } = await supabase.storage
      .from('profile-photos')
      .upload(uploadedPath, photo.file, { contentType: photo.file.type, upsert: false })

    if(uploadError){
      console.warn('UIUSSC profile photo upload failed', { message: uploadError.message })
      return { status: 'error', message: 'The profile picture could not be uploaded. Try a smaller image or continue without one.' }
    }

    const { data: publicUrlData } = supabase.storage.from('profile-photos').getPublicUrl(uploadedPath)
    publicPhotoUrl = publicUrlData.publicUrl
  }

  const rpc = supabase as unknown as RegistrationRpcClient
  const { error: finalizeError } = await rpc.rpc('finalize_uiussc_registration', {
    p_profile_photo_url: publicPhotoUrl,
  })

  if(finalizeError){
    if(uploadedPath){
      await supabase.storage.from('profile-photos').remove([uploadedPath])
    }
    console.warn('UIUSSC registration finalization failed', { code: finalizeError.code })
    return { status: 'error', message: safeRegistrationError(finalizeError) }
  }

  if(application.registration_type === 'ui_student') redirect('/student/dashboard')
  if(application.registration_type === 'panel_member') redirect('/panel/pending')
  redirect('/member/dashboard')
}
