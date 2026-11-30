import type { Metadata } from 'next'
import Link from 'next/link'
import { getUpdates } from '@/lib/content'
import { Page, PageBanner, UpdateRow } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'Updates' }

export default async function UpdatesPage({ searchParams }: { searchParams: Promise<{ kind?: string }> }) {
  const { kind } = await searchParams
  const all = await getUpdates()
  const list = kind === 'notice' || kind === 'news' ? all.filter((u) => u.kind === kind) : all
  const tab = (k: string | undefined, label: string) => (
    <Link
      href={k ? `/updates?kind=${k}` : '/updates'}
      aria-current={kind === k ? 'page' : undefined}
      className={`rounded-full px-4 py-1.5 text-sm font-bold ${kind === k ? 'bg-ink text-white' : 'border border-line bg-sheet hover:border-club'}`}
    >
      {label}
    </Link>
  )
  return (
    <>
      <PageBanner label="Notices & news" title="Updates" />
      <Page>
        <div className="grid max-w-3xl gap-5">
          <div className="flex gap-2">{tab(undefined, 'All')}{tab('notice', 'Notices')}{tab('news', 'News')}</div>
          {list.length === 0 ? <p className="text-muted">Nothing here yet.</p> : (
            <ul className="home-card grid divide-y divide-line p-2">{list.map((u) => <UpdateRow key={u.id} u={u} />)}</ul>
          )}
        </div>
      </Page>
    </>
  )
}
