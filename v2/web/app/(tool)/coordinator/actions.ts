'use server'

import { revalidatePath } from 'next/cache'
import { rpc } from '@/lib/supabase/server'
import { errorText } from '@/lib/blood/text'

export type CoordState = { error?: string; ok?: string; phone?: string; first_name?: string }

export async function grantExtra(_prev: CoordState, form: FormData): Promise<CoordState> {
  const id = String(form.get('request_id'))
  const res = await rpc('coord_grant_reveals', {
    p_request_id: id, p_extra: Number(form.get('extra')), p_reason: String(form.get('reason') ?? ''),
  })
  if (!res.ok) return { error: errorText(res.code) }
  revalidatePath(`/coordinator/${id}`)
  return { ok: 'Extra numbers granted. The student can open them now.' }
}

export async function addArea(_prev: CoordState, form: FormData): Promise<CoordState> {
  const id = String(form.get('request_id'))
  const res = await rpc('coord_add_area', { p_request_id: id, p_area_id: String(form.get('area_id')) })
  if (!res.ok) return { error: errorText(res.code) }
  revalidatePath(`/coordinator/${id}`)
  return { ok: 'Area added. Any new donors will appear on the student’s cards.' }
}

export async function revealDonor(_prev: CoordState, form: FormData): Promise<CoordState> {
  const res = await rpc<{ first_name: string; phone: string }>('coord_reveal_donor', {
    p_request_id: String(form.get('request_id')), p_donor_id: String(form.get('donor_id')),
  })
  if (!res.ok) return { error: errorText(res.code) }
  return { phone: res.data.phone, first_name: res.data.first_name }
}

export async function closeForStudent(_prev: CoordState, form: FormData): Promise<CoordState> {
  const id = String(form.get('request_id'))
  const res = await rpc('close_blood_request', { p_request_id: id, p_reason: String(form.get('reason')) })
  if (!res.ok) return { error: errorText(res.code) }
  revalidatePath('/coordinator')
  return { ok: 'The request has been closed.' }
}
