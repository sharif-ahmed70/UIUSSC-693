import Link from 'next/link'
import { requireEditor } from '@/lib/editor'
import { campaignStatus, formatDate, statusText, type Campaign, type Update } from '@/lib/content'
import { Notice } from '@/components/ui'

export const dynamic = 'force-dynamic'

export default async function EditHome() {
  const { supabase, isEditor } = await requireEditor('/edit')
  if (!isEditor) return <Notice tone="blood">This page is for the club’s content editors only. Ask a club admin to give you the editor role.</Notice>

  const [{ data: campaigns }, { data: updates }] = await Promise.all([
    supabase.from('campaigns').select('*').order('starts_on', { ascending: false }),
    supabase.from('updates').select('*').order('created_at', { ascending: false }).limit(20),
  ])

  return (
    <section className="grid gap-6">
      <h1 className="text-3xl font-bold">Editor</h1>
      <div className="grid grid-cols-2 gap-2">
        <Link href="/edit/update/new" className="grid min-h-14 place-items-center rounded-md bg-club font-bold text-white hover:bg-club-hover">+ New update</Link>
        <Link href="/edit/campaign/new" className="grid min-h-14 place-items-center rounded-md bg-ink font-bold text-white hover:bg-club">+ New campaign</Link>
      </div>

      <section className="grid gap-2">
        <h2 className="text-lg font-bold">Campaigns</h2>
        <ul className="grid gap-2">
          {((campaigns ?? []) as Campaign[]).map((c) => (
            <li key={c.id}>
              <Link href={`/edit/campaign/${c.id}`} className="grid rounded-lg bg-sheet px-4 py-3 hover:outline hover:outline-ink">
                <span className="font-semibold">{c.title}</span>
                <span className="text-sm text-muted">
                  {c.is_published ? statusText[campaignStatus(c)] : 'Draft, not on the site'} · {formatDate(c.starts_on)}
                </span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <section className="grid gap-2">
        <h2 className="text-lg font-bold">Recent updates</h2>
        <ul className="grid gap-2">
          {((updates ?? []) as Update[]).map((u) => (
            <li key={u.id}>
              <Link href={`/edit/update/${u.id}`} className="grid rounded-lg bg-sheet px-4 py-3 hover:outline hover:outline-ink">
                <span className="font-semibold">{u.title}</span>
                <span className="text-sm text-muted">{u.kind === 'notice' ? 'Notice' : 'News'} · {u.is_published ? 'Published' : 'Draft'}</span>
              </Link>
            </li>
          ))}
        </ul>
      </section>

      <Link href="/edit/site" className="font-semibold underline underline-offset-4">Site details and committee</Link>
    </section>
  )
}
