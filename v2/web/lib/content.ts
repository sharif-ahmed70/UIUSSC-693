import { supabaseServer } from '@/lib/supabase/server'

export type Way = { title: string; detail: string; link?: string }
export type Result = { value: string; label: string }

export type Campaign = {
  id: string
  slug: string
  title: string
  summary: string
  starts_on: string
  ends_on: string
  location: string
  cover_path: string | null
  ways: Way[]
  completed_at: string | null
  results: Result[]
  thanks_note: string | null
  is_published: boolean
}

export type Update = {
  id: string
  slug: string
  title: string
  body: string
  kind: 'news' | 'notice'
  is_pinned: boolean
  campaign_id: string | null
  photo_path: string | null
  is_published: boolean
  published_at: string | null
  created_at: string
}

export type Photo = { id: string; campaign_id: string | null; path: string; caption: string | null; sort: number }
export type Member = { id: string; year: number; name: string; position: string; sort: number }
export type Settings = Partial<Record<
  'tagline' | 'about' | 'contact_email' | 'contact_phone' | 'facebook_url' | 'office' | 'volunteer_form_url' | 'donor_form_url',
  string
>>

export { mediaUrl } from '@/lib/media'

export const todayDhaka = () =>
  new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Dhaka' }).format(new Date())

export type CampaignStatus = 'running' | 'upcoming' | 'ended' | 'completed'

export function campaignStatus(c: Pick<Campaign, 'starts_on' | 'ends_on' | 'completed_at'>, today = todayDhaka()): CampaignStatus {
  if (c.completed_at) return 'completed'
  if (c.starts_on > today) return 'upcoming'
  if (c.ends_on < today) return 'ended'
  return 'running'
}

export const statusText: Record<CampaignStatus, string> = {
  running: 'Running now',
  upcoming: 'Coming up',
  ended: 'Ended, results soon',
  completed: 'Completed',
}

const dateFmt = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'long', timeZone: 'UTC' })
const dateYearFmt = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' })

// "2026-12-01" → "1 December" (with the year only when it is not this year)
export function formatDate(d: string) {
  const day = new Date(`${d.slice(0, 10)}T00:00:00Z`)
  const thisYear = Number(todayDhaka().slice(0, 4))
  return (day.getUTCFullYear() === thisYear ? dateFmt : dateYearFmt).format(day)
}

export function formatRange(a: string, b: string) {
  return a === b ? formatDate(a) : `${formatDate(a)} – ${formatDate(b)}`
}

export function daysLeft(ends_on: string) {
  const ms = new Date(`${ends_on}T23:59:59+06:00`).getTime() - Date.now()
  const days = Math.max(0, Math.ceil(ms / 86_400_000))
  return days <= 1 ? 'Last day today' : `${days} days left`
}

export async function getSettings(): Promise<Settings> {
  const supabase = await supabaseServer()
  const { data } = await supabase.from('site_settings').select('key, value')
  return Object.fromEntries((data ?? []).map((r) => [r.key, r.value])) as Settings
}

export async function getCampaigns(): Promise<Campaign[]> {
  const supabase = await supabaseServer()
  const { data } = await supabase.from('campaigns').select('*').eq('is_published', true).order('starts_on', { ascending: false })
  return (data ?? []) as Campaign[]
}

export async function getCampaign(slug: string): Promise<Campaign | null> {
  const supabase = await supabaseServer()
  const { data } = await supabase.from('campaigns').select('*').eq('slug', slug).eq('is_published', true).maybeSingle()
  return data as Campaign | null
}

export async function getUpdates(opts: { limit?: number; campaignId?: string } = {}): Promise<Update[]> {
  const supabase = await supabaseServer()
  let q = supabase.from('updates').select('*').eq('is_published', true)
  if (opts.campaignId) q = q.eq('campaign_id', opts.campaignId)
  q = q.order('is_pinned', { ascending: false }).order('published_at', { ascending: false })
  if (opts.limit) q = q.limit(opts.limit)
  const { data } = await q
  return (data ?? []) as Update[]
}

export async function getUpdate(slug: string): Promise<Update | null> {
  const supabase = await supabaseServer()
  const { data } = await supabase.from('updates').select('*').eq('slug', slug).eq('is_published', true).maybeSingle()
  return data as Update | null
}

export async function getPhotos(campaignId?: string): Promise<Photo[]> {
  const supabase = await supabaseServer()
  let q = supabase.from('photos').select('*').order('sort').order('created_at')
  if (campaignId) q = q.eq('campaign_id', campaignId)
  const { data } = await q
  return (data ?? []) as Photo[]
}

export async function getCommittee(year?: number): Promise<{ years: number[]; year: number | null; members: Member[] }> {
  const supabase = await supabaseServer()
  const { data } = await supabase.from('committee_members').select('*').order('year', { ascending: false }).order('sort')
  const all = (data ?? []) as Member[]
  const years = [...new Set(all.map((m) => m.year))]
  const chosen = year && years.includes(year) ? year : years[0] ?? null
  return { years, year: chosen, members: all.filter((m) => m.year === chosen) }
}
