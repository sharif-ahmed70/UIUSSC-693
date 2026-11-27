import Link from 'next/link'
import { notFound } from 'next/navigation'
import { requireEditor } from '@/lib/editor'
import type { Update } from '@/lib/content'
import { Notice } from '@/components/ui'
import { UpdateEditor } from './UpdateEditor'

export const dynamic = 'force-dynamic'

export default async function EditUpdate({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Promise<{ saved?: string; campaign?: string }>
}) {
  const { id } = await params
  const { saved, campaign } = await searchParams
  const { supabase, isEditor } = await requireEditor(`/edit/update/${id}`)
  if (!isEditor) return <Notice tone="blood">এই পাতা শুধু ক্লাবের কনটেন্ট সম্পাদকের জন্য।</Notice>

  const { data: campaigns } = await supabase.from('campaigns').select('id, title').order('starts_on', { ascending: false })
  let update: Update | null = null
  if (id !== 'new') {
    const { data } = await supabase.from('updates').select('*').eq('id', id).maybeSingle()
    if (!data) notFound()
    update = data as Update
  }

  return (
    <section className="grid gap-5">
      <Link href="/edit" className="text-[15px] underline underline-offset-4">সম্পাদনার তালিকা</Link>
      <h1 className="text-2xl font-bold">{update ? 'আপডেট সম্পাদনা' : 'নতুন আপডেট'}</h1>
      {saved && <Notice tone="go">সংরক্ষণ হয়েছে।</Notice>}
      <UpdateEditor update={update} campaigns={(campaigns ?? []) as { id: string; title: string }[]} defaultCampaign={campaign} />
    </section>
  )
}
