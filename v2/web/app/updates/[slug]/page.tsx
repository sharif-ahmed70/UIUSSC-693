import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import { supabaseServer } from '@/lib/supabase/server'
import { formatDate, getUpdate, mediaUrl } from '@/lib/content'
import { Display, Page } from '@/components/content'

export const dynamic = 'force-dynamic'

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const u = await getUpdate((await params).slug)
  return u ? { title: u.title } : {}
}

export default async function UpdatePage({ params }: { params: Promise<{ slug: string }> }) {
  const u = await getUpdate((await params).slug)
  if (!u) notFound()
  let campaign: { slug: string; title: string } | null = null
  if (u.campaign_id) {
    const supabase = await supabaseServer()
    const { data } = await supabase.from('campaigns').select('slug, title').eq('id', u.campaign_id).eq('is_published', true).maybeSingle()
    campaign = data
  }
  return (
    <Page>
      <article className="grid max-w-3xl gap-5">
        <Link href="/updates" className="text-sm font-bold underline decoration-club decoration-2 underline-offset-4">← All updates</Link>
        <p className="eyebrow">{u.kind === 'notice' ? 'Notice' : 'News'} · {formatDate(u.published_at ?? u.created_at)}</p>
        <Display className="text-4xl sm:text-5xl">{u.title}</Display>
        {u.photo_path && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={mediaUrl(u.photo_path)} alt="" className="w-full rounded-[1.1rem] object-cover shadow-xl" />
        )}
        <p className="prose-text text-lg leading-8">{u.body}</p>
        {campaign && (
          <Link href={`/campaigns/${campaign.slug}`} className="justify-self-start rounded-md bg-ink px-5 py-2.5 text-sm font-bold text-white hover:bg-club">
            See the {campaign.title} campaign
          </Link>
        )}
      </article>
    </Page>
  )
}
