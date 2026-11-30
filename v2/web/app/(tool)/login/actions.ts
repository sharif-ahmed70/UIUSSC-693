'use server'

import { redirect } from 'next/navigation'
import { supabaseServer } from '@/lib/supabase/server'
import { cleanEmail, suggestEmail } from '@/lib/email'

export type LoginState = {
  step: 'email' | 'code'; email: string; error?: string; info?: string
  checked?: string // the address we questioned; typing it again sends the code anyway
}

const emailOk = (e: string) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e)

export async function sendCode(_prev: LoginState, form: FormData): Promise<LoginState> {
  const email = cleanEmail(String(form.get('email') ?? ''))
  if (!emailOk(email)) return { step: 'email', email, error: 'That email address doesn’t look right. Enter the full address, including the @.' }
  // A likely typo: offer the fix once. Sending the same address again means "I meant it".
  const suggestion = suggestEmail(email)
  if (suggestion && String(form.get('checked') ?? '') !== email) {
    return { step: 'email', email: suggestion, checked: email,
      error: `Did you mean ${suggestion}? If so, press "Send code" again. If your first address was right, type it again.` }
  }
  const supabase = await supabaseServer()
  const { error } = await supabase.auth.signInWithOtp({ email, options: { shouldCreateUser: true } })
  if (error) {
    return { step: 'email', email, error: 'We couldn’t send the code. Try again in a minute.' }
  }
  return { step: 'code', email, info: `We sent a 6-digit code to ${email}.` }
}

export async function verifyCode(prev: LoginState, form: FormData): Promise<LoginState> {
  if (form.get('intent') === 'back') return { step: 'email', email: prev.email }
  const token = String(form.get('code') ?? '').replace(/\D/g, '')
  if (token.length !== 6) return { ...prev, error: 'Enter the 6-digit code from your email.' }
  const supabase = await supabaseServer()
  const { error } = await supabase.auth.verifyOtp({ email: prev.email, token, type: 'email' })
  if (error) return { ...prev, error: 'That code is wrong or has expired. Ask for a new code.' }
  const next = String(form.get('next') ?? '/blood')
  redirect(next.startsWith('/') && !next.startsWith('//') ? next : '/blood')
}

export async function signOut(form?: FormData) {
  const supabase = await supabaseServer()
  await supabase.auth.signOut()
  const next = String(form?.get('next') ?? '')
  redirect(next.startsWith('/') && !next.startsWith('//') ? `/login?next=${encodeURIComponent(next)}` : '/login')
}
