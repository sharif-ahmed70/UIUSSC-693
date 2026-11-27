import type { Metadata } from 'next'
import Link from 'next/link'
import { getCommittee, getSettings } from '@/lib/content'
import { bn } from '@/lib/blood/text'
import { Display, Page } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'আমাদের কথা' }

export default async function AboutPage({ searchParams }: { searchParams: Promise<{ year?: string }> }) {
  const { year } = await searchParams
  const [settings, committee] = await Promise.all([getSettings(), getCommittee(year ? Number(year) : undefined)])
  return (
    <Page>
      <section className="grid gap-4">
        <Display className="text-3xl sm:text-4xl">আমাদের কথা</Display>
        <p className="prose-bn text-lg">{settings.about ?? 'ক্লাবের পরিচিতি শিগগির যোগ হবে।'}</p>
      </section>

      <section id="committee" className="grid gap-4">
        <div className="flex flex-wrap items-baseline gap-3">
          <Display as="h2" className="text-2xl">কমিটি {committee.year ? bn(committee.year) : ''}</Display>
          {committee.years.length > 1 && (
            <nav aria-label="কমিটির বছর" className="flex gap-2">
              {committee.years.map((y) => (
                <Link
                  key={y} href={`/about?year=${y}#committee`} aria-current={y === committee.year ? 'page' : undefined}
                  className={`rounded-full px-3 py-1 text-[15px] tabular ${y === committee.year ? 'bg-ink text-white' : 'bg-sheet'}`}
                >
                  {bn(y)}
                </Link>
              ))}
            </nav>
          )}
        </div>
        {committee.members.length === 0 ? <p className="text-muted">কমিটির তালিকা শিগগির যোগ হবে।</p> : (
          <ul className="grid gap-x-6 gap-y-3 sm:grid-cols-2 lg:grid-cols-3">
            {committee.members.map((m) => (
              <li key={m.id} className="grid border-b border-line pb-2">
                <span className="font-semibold">{m.name}</span>
                <span className="text-[15px] text-muted">{m.position}</span>
              </li>
            ))}
          </ul>
        )}
      </section>
    </Page>
  )
}
