import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import { supabaseServer } from '@/lib/supabase/server'
import { dateBn, getUpdate, mediaUrl } from '@/lib/content'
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
      <article className="grid max-w-3xl gap-4">
        <Link href="/updates" className="text-[15px] underline underline-offset-4">সব আপডেট</Link>
        <p className="text-[15px] text-muted">{u.kind === 'notice' ? 'নোটিশ' : 'খবর'}। {dateBn(u.published_at ?? u.created_at)}</p>
        <Display className="text-3xl sm:text-4xl">{u.title}</Display>
        {u.photo_path && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={mediaUrl(u.photo_path)} alt="" className="w-full rounded-xl object-cover" />
        )}
        <p className="prose-bn text-lg">{u.body}</p>
        {campaign && (
          <Link href={`/campaigns/${campaign.slug}`} className="justify-self-start rounded-lg bg-club px-4 py-2 font-semibold text-white hover:bg-[#9a3412]">
            {campaign.title} ক্যাম্পেইন দেখুন
          </Link>
        )}
      </article>
    </Page>
  )
}
