'use server'

import { redirect } from 'next/navigation'
import { rpc, type RpcResult } from '@/lib/supabase/server'
import { errorText } from '@/lib/blood/text'
import type { RevealResult, Snapshot } from '@/lib/blood/types'

export type FormState = { error?: string }

export async function verifyStudent(_prev: FormState, form: FormData): Promise<FormState> {
  const res = await rpc('verify_student_by_email', {
    p_full_name: String(form.get('full_name') ?? ''),
    p_student_id: String(form.get('student_id') ?? '').replace(/\D/g, ''),
    p_phone: String(form.get('phone') ?? ''),
  })
  if (!res.ok) return { error: errorText(res.code) }
  redirect('/blood')
}

export async function createRequest(_prev: FormState, form: FormData): Promise<FormState> {
  const neededLocal = String(form.get('needed_at') ?? '')
  // datetime-local has no zone; the form is always filled in Dhaka time.
  const neededAt = neededLocal ? new Date(`${neededLocal}:00+06:00`).toISOString() : null
  const res = await rpc('create_blood_request', {
    p_blood_group: String(form.get('blood_group') ?? ''),
    p_component: String(form.get('component') ?? ''),
    p_units: Number(form.get('units') ?? 1),
    p_hospital_id: String(form.get('hospital_id') ?? ''),
    p_needed_at: neededAt,
  })
  if (!res.ok) return { error: errorText(res.code) }
  redirect('/blood/request')
}

export async function revealContact(requestId: string, cardId: string): Promise<RpcResult<RevealResult>> {
  return rpc<RevealResult>('reveal_donor_contact', { p_request_id: requestId, p_card_id: cardId })
}

export async function reportOutcome(revealId: string, outcome: string, minutes?: number): Promise<RpcResult<Snapshot>> {
  return rpc<Snapshot>('report_contact_outcome', {
    p_reveal_id: revealId, p_outcome: outcome, p_callback_minutes: minutes ?? null,
  })
}

export async function refreshRequest(requestId: string): Promise<RpcResult<Snapshot>> {
  return rpc<Snapshot>('get_my_request', { p_request_id: requestId })
}

export async function askForHelp(requestId: string, note: string): Promise<RpcResult<Snapshot>> {
  return rpc<Snapshot>('request_help', { p_request_id: requestId, p_note: note })
}

export async function addNearbyArea(requestId: string, areaId: string): Promise<RpcResult<Snapshot>> {
  return rpc<Snapshot>('add_nearby_area', { p_request_id: requestId, p_area_id: areaId })
}

export async function closeRequest(requestId: string, reason: 'arranged_elsewhere' | 'no_longer_needed'): Promise<RpcResult<Snapshot>> {
  return rpc<Snapshot>('close_blood_request', { p_request_id: requestId, p_reason: reason })
}
