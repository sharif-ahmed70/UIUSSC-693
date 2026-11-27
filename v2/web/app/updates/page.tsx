import type { Metadata } from 'next'
import Link from 'next/link'
import { getUpdates } from '@/lib/content'
import { Display, Page, UpdateRow } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'আপডেট' }

export default async function UpdatesPage({ searchParams }: { searchParams: Promise<{ kind?: string }> }) {
  const { kind } = await searchParams
  const all = await getUpdates()
  const list = kind === 'notice' || kind === 'news' ? all.filter((u) => u.kind === kind) : all
  const tab = (k: string | undefined, label: string) => (
    <Link
      href={k ? `/updates?kind=${k}` : '/updates'}
      aria-current={kind === k ? 'page' : undefined}
      className={`rounded-full px-4 py-1.5 text-[15px] ${kind === k ? 'bg-ink text-white' : 'bg-sheet hover:outline hover:outline-ink'}`}
    >
      {label}
    </Link>
  )
  return (
    <Page>
      <div className="grid gap-4">
        <Display className="text-3xl sm:text-4xl">আপডেট</Display>
        <div className="flex gap-2">{tab(undefined, 'সব')}{tab('notice', 'নোটিশ')}{tab('news', 'খবর')}</div>
      </div>
      {list.length === 0 ? <p className="text-muted">এখানে এখনও কিছু নেই।</p> : (
        <ul className="grid max-w-3xl divide-y divide-line">{list.map((u) => <UpdateRow key={u.id} u={u} />)}</ul>
      )}
    </Page>
  )
}
