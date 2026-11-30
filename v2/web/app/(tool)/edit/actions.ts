'use server'

import { revalidatePath } from 'next/cache'
import { redirect } from 'next/navigation'
import { supabaseServer } from '@/lib/supabase/server'

export type EditState = { error?: string; ok?: string }

const s = (f: FormData, k: string) => String(f.get(k) ?? '').trim()

function dbError(e: { code?: string; message?: string }): string {
  if (e.code === '23505') return 'This link name is already used. Choose another.'
  if (e.code === '23514') return 'Some fields are not right: the link name may only use lowercase letters, numbers and hyphens, the end date must be after the start, and texts must not be too short or too long.'
  if (e.code === '42501') return 'You don’t have permission to do this. Ask a club admin for the editor role.'
  return 'Not saved. Please try again.'
}

function list<T>(form: FormData, build: (i: number) => T | null): T[] {
  return [0, 1, 2].map(build).filter((x): x is T => x !== null)
}

export async function saveCampaign(_prev: EditState, form: FormData): Promise<EditState> {
  const supabase = await supabaseServer()
  const id = s(form, 'id')
  const row = {
    slug: s(form, 'slug').toLowerCase(),
    title: s(form, 'title'),
    summary: s(form, 'summary'),
    starts_on: s(form, 'starts_on'),
    ends_on: s(form, 'ends_on'),
    location: s(form, 'location'),
    cover_path: s(form, 'cover_path') || null,
    ways: list(form, (i) => (s(form, `way_title_${i}`)
      ? { title: s(form, `way_title_${i}`), detail: s(form, `way_detail_${i}`), link: s(form, `way_link_${i}`) }
      : null)),
    results: list(form, (i) => (s(form, `result_value_${i}`) && s(form, `result_label_${i}`)
      ? { value: s(form, `result_value_${i}`), label: s(form, `result_label_${i}`) }
      : null)),
    thanks_note: s(form, 'thanks_note') || null,
    is_published: form.get('is_published') === 'on',
  }
  const intent = s(form, 'intent')
  const extra = intent === 'complete' ? { completed_at: new Date().toISOString() } : intent === 'reopen' ? { completed_at: null } : {}

  const res = id
    ? await supabase.from('campaigns').update({ ...row, ...extra }).eq('id', id).select('id').single()
    : await supabase.from('campaigns').insert({ ...row, ...extra }).select('id').single()
  if (res.error) return { error: dbError(res.error) }
  revalidatePath('/', 'layout')
  if (!id) redirect(`/edit/campaign/${res.data.id}?saved=1`)
  return {
    ok: intent === 'complete' ? 'Campaign published as completed. The same link now shows the results.'
      : row.is_published ? 'Saved and published on the site.' : 'Saved as a draft. Not shown on the site.',
  }
}

export async function addPhotos(campaignId: string, paths: string[]): Promise<EditState> {
  const supabase = await supabaseServer()
  const { error } = await supabase.from('photos').insert(paths.map((path, i) => ({ campaign_id: campaignId, path, sort: i })))
  if (error) return { error: dbError(error) }
  revalidatePath('/', 'layout')
  return { ok: 'Photos added.' }
}

export async function deletePhoto(id: string, path: string): Promise<EditState> {
  const supabase = await supabaseServer()
  const { error } = await supabase.from('photos').delete().eq('id', id)
  if (error) return { error: dbError(error) }
  await supabase.storage.from('media').remove([path])
  revalidatePath('/', 'layout')
  return { ok: 'Photo removed.' }
}

export async function saveUpdate(_prev: EditState, form: FormData): Promise<EditState> {
  const supabase = await supabaseServer()
  const id = s(form, 'id')
  const row = {
    slug: s(form, 'slug').toLowerCase(),
    title: s(form, 'title'),
    body: s(form, 'body'),
    kind: s(form, 'kind') === 'notice' ? 'notice' : 'news',
    is_pinned: form.get('is_pinned') === 'on',
    campaign_id: s(form, 'campaign_id') || null,
    photo_path: s(form, 'photo_path') || null,
    is_published: form.get('is_published') === 'on',
  }
  const res = id
    ? await supabase.from('updates').update(row).eq('id', id).select('id').single()
    : await supabase.from('updates').insert(row).select('id').single()
  if (res.error) return { error: dbError(res.error) }
  revalidatePath('/', 'layout')
  if (!id) redirect(`/edit/update/${res.data.id}?saved=1`)
  return { ok: row.is_published ? 'Saved and published on the site.' : 'Saved as a draft.' }
}

export async function deleteUpdate(form: FormData) {
  const supabase = await supabaseServer()
  await supabase.from('updates').delete().eq('id', s(form, 'id'))
  revalidatePath('/', 'layout')
  redirect('/edit')
}

export async function saveSettings(_prev: EditState, form: FormData): Promise<EditState> {
  const supabase = await supabaseServer()
  const keys = ['tagline', 'about', 'contact_email', 'contact_phone', 'facebook_url', 'office', 'volunteer_form_url', 'donor_form_url']
  const rows = keys.map((key) => ({ key, value: s(form, key) }))
  const keep = rows.filter((r) => r.value)
  const drop = rows.filter((r) => !r.value).map((r) => r.key)
  const up = await supabase.from('site_settings').upsert(keep)
  if (up.error) return { error: dbError(up.error) }
  if (drop.length) await supabase.from('site_settings').delete().in('key', drop)
  revalidatePath('/', 'layout')
  return { ok: 'Site details saved.' }
}

export async function addMember(_prev: EditState, form: FormData): Promise<EditState> {
  const supabase = await supabaseServer()
  const { error } = await supabase.from('committee_members').insert({
    year: Number(s(form, 'year')), name: s(form, 'name'), position: s(form, 'position'), sort: Number(s(form, 'sort') || 0),
  })
  if (error) return { error: dbError(error) }
  revalidatePath('/', 'layout')
  return { ok: 'Added to the committee.' }
}

export async function deleteMember(form: FormData) {
  const supabase = await supabaseServer()
  await supabase.from('committee_members').delete().eq('id', s(form, 'id'))
  revalidatePath('/', 'layout')
}
