import { z } from 'zod'
import { academicDepartments, academicPrograms } from '@/data/registration'

const bangladeshPhonePattern = /^\+8801[3-9]\d{8}$/
const studentIdPattern = /^[A-Z0-9-]{4,32}$/

export const registrationSchema = z.object({
  fullName: z.string().trim().min(2, 'Enter your full name.').max(120),
  email: z.email('Enter a valid official UIU email.').trim().toLowerCase().max(254),
  phone: z.string().regex(bangladeshPhonePattern, 'Enter a valid Bangladesh phone number.'),
  studentId: z.string().trim().toUpperCase().regex(studentIdPattern, 'Enter a valid UIU Student ID.'),
  academicDepartment: z.enum(academicDepartments, { error: 'Select your academic department.' }),
  program: z.enum(academicPrograms, { error: 'Select your academic program.' }),
  batch: z.string().trim().min(2, 'Enter your batch.').max(30),
  password: z
    .string()
    .min(10, 'Password must be at least 10 characters.')
    .max(72, 'Password must be 72 characters or fewer.')
    .regex(/[a-z]/, 'Password must include a lowercase letter.')
    .regex(/[A-Z]/, 'Password must include an uppercase letter.')
    .regex(/\d/, 'Password must include a number.'),
  confirmPassword: z.string(),
  registrationType: z.enum(['ui_student', 'general_member', 'panel_member']),
  priorMembershipStatus: z.enum(['existing_club_member', 'not_club_member']),
  requestedPositionId: z.string().trim(),
  requestedDepartmentId: z.string().trim(),
  consent: z.literal('on', { error: 'Confirm that your information is accurate.' }),
  website: z.literal(''),
}).superRefine((value, context) => {
  if(value.password !== value.confirmPassword){
    context.addIssue({ code: 'custom', path: ['confirmPassword'], message: 'Passwords do not match.' })
  }

  if(value.registrationType === 'panel_member'){
    if(!z.uuid().safeParse(value.requestedPositionId).success){
      context.addIssue({ code: 'custom', path: ['requestedPositionId'], message: 'Select a requested position.' })
    }

    if(value.requestedDepartmentId && !z.uuid().safeParse(value.requestedDepartmentId).success){
      context.addIssue({ code: 'custom', path: ['requestedDepartmentId'], message: 'Select a valid requested department.' })
    }
  }

  if(value.registrationType === 'ui_student' && value.priorMembershipStatus !== 'not_club_member'){
    context.addIssue({ code: 'custom', path: ['registrationType'], message: 'Select a valid UIU Student account type.' })
  }

  if(value.registrationType !== 'ui_student' && value.priorMembershipStatus !== 'existing_club_member'){
    context.addIssue({ code: 'custom', path: ['registrationType'], message: 'Club account types require existing UIUSSC membership.' })
  }
})

export const phoneOtpSchema = z.object({
  token: z.string().trim().regex(/^\d{6}$/, 'Enter the 6-digit verification code.'),
})

export function normalizeRegistrationPhone(value: string){
  const compact = value.trim().replace(/[^\d+]/g, '')

  if(compact.startsWith('+880')) return compact
  if(compact.startsWith('880')) return `+${compact}`
  if(compact.startsWith('0')) return `+88${compact}`
  return compact
}

export function normalizeRegistrationStudentId(value: string){
  return value.trim().toUpperCase().replace(/\s+/g, '')
}
