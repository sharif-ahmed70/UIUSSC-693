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
  if (!emailOk(email)) return { step: 'email', email, error: 'ইমেইল ঠিকানাটি ঠিক নেই। @ চিহ্নসহ পুরো ঠিকানা লিখুন।' }
  // A likely typo: offer the fix once. Sending the same address again means "I meant it".
  const suggestion = suggestEmail(email)
  if (suggestion && String(form.get('checked') ?? '') !== email) {
    return { step: 'email', email: suggestion, checked: email,
      error: `ঠিকানাটা কি ${suggestion}? ঠিক থাকলে আবার "কোড পাঠান" চাপুন। আগেরটাই ঠিক হলে সেটা আবার লিখুন।` }
  }
  const supabase = await supabaseServer()
  const { error } = await supabase.auth.signInWithOtp({ email, options: { shouldCreateUser: true } })
  if (error) {
    return { step: 'email', email, error: 'কোড পাঠানো যায়নি। এক মিনিট পর আবার চেষ্টা করুন।' }
  }
  return { step: 'code', email, info: `${email} ঠিকানায় ৬ সংখ্যার একটি কোড পাঠানো হয়েছে।` }
}

export async function verifyCode(prev: LoginState, form: FormData): Promise<LoginState> {
  if (form.get('intent') === 'back') return { step: 'email', email: prev.email }
  const token = String(form.get('code') ?? '').replace(/\D/g, '')
  if (token.length !== 6) return { ...prev, error: 'ইমেইলে আসা ৬ সংখ্যার কোডটি লিখুন।' }
  const supabase = await supabaseServer()
  const { error } = await supabase.auth.verifyOtp({ email: prev.email, token, type: 'email' })
  if (error) return { ...prev, error: 'কোডটি মেলেনি বা মেয়াদ শেষ। আবার কোড চেয়ে নিন।' }
  const next = String(form.get('next') ?? '/blood')
  redirect(next.startsWith('/') && !next.startsWith('//') ? next : '/blood')
}

export async function signOut(form?: FormData) {
  const supabase = await supabaseServer()
  await supabase.auth.signOut()
  const next = String(form?.get('next') ?? '')
  redirect(next.startsWith('/') && !next.startsWith('//') ? `/login?next=${encodeURIComponent(next)}` : '/login')
}
