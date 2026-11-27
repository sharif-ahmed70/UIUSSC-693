'use server'

import { rpc } from '@/lib/supabase/server'
import { errorText } from '@/lib/blood/text'

export type DonorView = {
  first_name: string
  blood_group: string
  status: 'pending_consent' | 'active' | 'needs_review' | 'withdrawn'
  consent_direct_share: boolean
  phone_masked: string | null
  areas: string[]
  last_donation_date: string | null
  paused_until: string | null
  unavailable_until: string | null
  shared_last_30_days: number
  questions: string[]
}

export type DonorState = { view?: DonorView; error?: string; ok?: string; withdrawn?: boolean }

export async function saveDetails(token: string, _prev: DonorState, form: FormData): Promise<DonorState> {
  const res = await rpc<DonorView>('donor_portal_update', {
    p_token: token,
    p_first_name: String(form.get('first_name') ?? ''),
    p_phone: String(form.get('phone') ?? ''),
    p_area_ids: form.getAll('areas').map(String),
    p_last_donation_date: String(form.get('last_donation_date') ?? '') || null,
  })
  return res.ok ? { view: res.data, ok: 'তথ্য সংরক্ষণ হয়েছে।' } : { error: errorText(res.code) }
}

export async function setConsent(token: string, consent: boolean): Promise<DonorState> {
  const res = await rpc<DonorView>('donor_portal_set_consent', { p_token: token, p_consent: consent })
  return res.ok
    ? { view: res.data, ok: consent ? 'ধন্যবাদ। যাচাইকৃত শিক্ষার্থীরা প্রয়োজনে আপনাকে কল করতে পারবেন।' : 'এখন থেকে কেউ আপনার নম্বর পাবেন না।' }
    : { error: errorText(res.code) }
}

export async function pause(token: string, days: number | null): Promise<DonorState> {
  const res = await rpc<DonorView>('donor_portal_pause', { p_token: token, p_days: days })
  return res.ok ? { view: res.data, ok: days === 0 ? 'আবার চালু হয়েছে।' : 'বিরতি চালু হয়েছে।' } : { error: errorText(res.code) }
}

export async function withdraw(token: string): Promise<DonorState> {
  const res = await rpc('donor_portal_withdraw', { p_token: token })
  return res.ok ? { withdrawn: true } : { error: errorText(res.code) }
}

export async function reportMisuse(token: string, note: string): Promise<DonorState> {
  const res = await rpc('donor_portal_report_misuse', { p_token: token, p_note: note })
  return res.ok ? { ok: 'রিপোর্ট পাওয়া গেছে। ব্লাড টিম বিষয়টি দেখবে।' } : { error: errorText(res.code) }
}
