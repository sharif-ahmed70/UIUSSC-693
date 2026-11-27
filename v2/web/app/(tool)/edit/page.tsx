import Link from 'next/link'
import { requireEditor } from '@/lib/editor'
import { campaignStatus, dateBn, statusBn, type Campaign, type Update } from '@/lib/content'
import { Notice } from '@/components/ui'

export const dynamic = 'force-dynamic'

export default async function EditHome() {
  const { supabase, isEditor } = await requireEditor('/edit')
  if (!isEditor) return <Notice tone="blood">এই পাতা শুধু ক্লাবের কনটেন্ট সম্পাদকের জন্য। ভূমিকা পেতে ক্লাবের অ্যাডমিনকে বলুন।</Notice>

  const [{ data: campaigns }, { data: updates }] = await Promise.all([
    supabase.from('campaigns').select('*').order('starts_on', { ascending: false }),
    supabase.from('updates').select('*').order('created_at', { ascending: false }).limit(20),
  ])

  return (
    <section className="grid gap-6">
      <h1 className="text-2xl font-bold">সম্পাদনা</h1>
      <div className="grid grid-cols-2 gap-2">
        <Link href="/edit/update/new" className="grid min-h-14 place-items-center rounded-lg bg-club font-semibold text-white">+ নতুন আপডেট</Link>
        <Link href="/edit/campaign/new" className="grid min-h-14 place-items-center rounded-lg bg-ink font-semibold text-white">+ নতুন ক্যাম্পেইন</Link>
      </div>

      <section className="grid gap-2">
        <h2 className="text-lg font-bold">ক্যাম্পেইন</h2>
        <ul className="grid gap-2">
          {((campaigns ?? []) as Campaign[]).map((c) => (
            <li key={c.id}>
              <Link href={`/edit/campaign/${c.id}`} className="grid rounded-lg bg-sheet px-4 py-3 hover:outline hover:outline-ink">
                <span className="font-semibold">{c.title}</span>
                <span className="text-sm text-muted">
                  {c.is_published ? statusBn[campaignStatus(c)] : 'খসড়া, সাইটে নেই'}। {dateBn(c.starts_on)}
                </span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <section className="grid gap-2">
        <h2 className="text-lg font-bold">সাম্প্রতিক আপডেট</h2>
        <ul className="grid gap-2">
          {((updates ?? []) as Update[]).map((u) => (
            <li key={u.id}>
              <Link href={`/edit/update/${u.id}`} className="grid rounded-lg bg-sheet px-4 py-3 hover:outline hover:outline-ink">
                <span className="font-semibold">{u.title}</span>
                <span className="text-sm text-muted">{u.kind === 'notice' ? 'নোটিশ' : 'খবর'}। {u.is_published ? 'প্রকাশিত' : 'খসড়া'}</span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <Link href="/edit/site" className="font-semibold underline underline-offset-4">সাইটের তথ্য আর কমিটি</Link>
    </section>
  )
}
