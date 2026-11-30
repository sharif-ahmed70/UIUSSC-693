import Link from 'next/link'
import { notFound } from 'next/navigation'
import { requireEditor } from '@/lib/editor'
import type { Campaign, Photo } from '@/lib/content'
import { Notice } from '@/components/ui'
import { CampaignEditor } from './CampaignEditor'

export const dynamic = 'force-dynamic'

export default async function EditCampaign({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Promise<{ saved?: string }>
}) {
  const { id } = await params
  const { saved } = await searchParams
  const { supabase, isEditor } = await requireEditor(`/edit/campaign/${id}`)
  if (!isEditor) return <Notice tone="blood">This page is for the club’s content editors only.</Notice>

  let campaign: Campaign | null = null
  let photos: Photo[] = []
  if (id !== 'new') {
    const [{ data: c }, { data: p }] = await Promise.all([
      supabase.from('campaigns').select('*').eq('id', id).maybeSingle(),
      supabase.from('photos').select('*').eq('campaign_id', id).order('sort').order('created_at'),
    ])
    if (!c) notFound()
    campaign = c as Campaign
    photos = (p ?? []) as Photo[]
  }

  return (
    <section className="grid gap-5">
      <Link href="/edit" className="text-[15px] underline underline-offset-4">← Editor home</Link>
      <h1 className="text-2xl font-bold">{campaign ? 'Edit campaign' : 'New campaign'}</h1>
      {saved && <Notice tone="go">Saved.</Notice>}
      <CampaignEditor campaign={campaign} photos={photos} />
    </section>
  )
}
