'use client'

import { useActionState } from 'react'
import { completeRegistrationAction, sendPhoneVerificationAction } from '@/features/registration/actions'
import { initialVerificationState } from '@/features/registration/types'

type RegistrationVerificationFormProps = {
  phone: string
  phoneVerified: boolean
  allowProfilePhoto: boolean
}

export default function RegistrationVerificationForm({ phone, phoneVerified, allowProfilePhoto }: RegistrationVerificationFormProps){
  const [sendState, sendAction, sending] = useActionState(sendPhoneVerificationAction, initialVerificationState)
  const [completeState, completeAction, completing] = useActionState(completeRegistrationAction, initialVerificationState)
  const otpSent = phoneVerified || sendState.status === 'otp_sent'

  return (
    <div className="space-y-6 rounded-md border border-slate-200 bg-white p-5 shadow-xl shadow-slate-900/5 sm:p-8">
      <div>
        <p className="text-xs font-bold uppercase tracking-[0.16em] text-uiussc-orange">Final verification</p>
        <h2 className="mt-2 text-2xl font-extrabold text-uiussc-charcoal">Verify your phone</h2>
        <p className="mt-2 leading-7 text-slate-600">A verification code will be sent to {maskPhone(phone)}.</p>
      </div>

      <form action={sendAction}>
        <button type="submit" disabled={sending || phoneVerified} className="min-h-11 rounded-md border border-uiussc-navy px-5 py-2.5 text-sm font-bold text-uiussc-navy transition hover:bg-uiussc-navy hover:text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/25 disabled:cursor-not-allowed disabled:opacity-60">
          {phoneVerified ? 'Phone verified' : sending ? 'Sending code...' : 'Send verification code'}
        </button>
      </form>

      {sendState.message && <Status message={sendState.message} error={sendState.status === 'error'} />}

      {otpSent && (
        <form action={completeAction} className="space-y-5" encType="multipart/form-data">
          {!phoneVerified && (
            <div className="space-y-2">
              <label htmlFor="token" className="text-sm font-bold text-slate-800">6-digit verification code <span className="text-uiussc-orange">*</span></label>
              <input id="token" name="token" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6} required className="field" aria-describedby={completeState.fieldErrors?.token ? 'token-error' : undefined} />
              {completeState.fieldErrors?.token?.[0] && <p id="token-error" className="text-sm font-semibold text-red-700">{completeState.fieldErrors.token[0]}</p>}
            </div>
          )}

          {allowProfilePhoto && (
            <div className="space-y-2">
              <label htmlFor="profilePhoto" className="text-sm font-bold text-slate-800">Profile Picture <span className="font-normal text-slate-500">(optional)</span></label>
              <input id="profilePhoto" name="profilePhoto" type="file" accept="image/jpeg,image/png,image/webp" className="field file:mr-4 file:rounded-md file:border-0 file:bg-slate-100 file:px-4 file:py-2 file:text-sm file:font-bold file:text-uiussc-navy" aria-describedby="profile-photo-note" />
              <p id="profile-photo-note" className="text-xs leading-5 text-slate-500">JPG, PNG, or WebP. Maximum 2 MB. Club profile pictures are publicly viewable.</p>
            </div>
          )}

          {completeState.message && <Status message={completeState.message} error />}

          <button type="submit" disabled={completing} className="min-h-12 rounded-md bg-uiussc-orange px-6 py-3 text-sm font-extrabold text-white shadow-lg shadow-uiussc-orange/20 transition hover:bg-[#e85d00] focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/30 disabled:cursor-not-allowed disabled:opacity-60">
            {completing ? 'Completing registration...' : 'Complete Registration'}
          </button>
        </form>
      )}
    </div>
  )
}

function maskPhone(phone: string){
  return phone.length > 4 ? `${phone.slice(0, 4)}******${phone.slice(-3)}` : 'your registered number'
}

function Status({ message, error = false }: { message: string; error?: boolean }){
  return (
    <div className={`rounded-md border p-4 text-sm font-semibold ${error ? 'border-red-200 bg-red-50 text-red-800' : 'border-emerald-200 bg-emerald-50 text-emerald-900'}`} role="status">
      {message}
    </div>
  )
}
