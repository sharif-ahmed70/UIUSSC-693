import type { Metadata } from 'next'
import Link from 'next/link'
import { getCommittee, getSettings } from '@/lib/content'
import { Display, Page, PageBanner } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'About' }

export default async function AboutPage({ searchParams }: { searchParams: Promise<{ year?: string }> }) {
  const { year } = await searchParams
  const [settings, committee] = await Promise.all([getSettings(), getCommittee(year ? Number(year) : undefined)])
  return (
    <>
      <PageBanner label="About UIUSSC" title="Students serving communities with purpose" />
      <Page>
        <section className="home-card p-6 sm:p-8">
          <p className="prose-text text-lg leading-8">{settings.about || 'The club introduction will be added soon.'}</p>
        </section>

        <section id="committee" className="grid gap-6">
          <div className="flex flex-wrap items-end gap-4">
            <div className="grid gap-2">
              <p className="eyebrow">Leadership</p>
              <Display as="h2" className="text-3xl">Committee {committee.year ?? ''}</Display>
            </div>
            {committee.years.length > 1 && (
              <nav aria-label="Committee year" className="flex gap-2">
                {committee.years.map((y) => (
                  <Link
                    key={y} href={`/about?year=${y}#committee`} aria-current={y === committee.year ? 'page' : undefined}
                    className={`rounded-full px-3 py-1 text-sm font-bold tabular ${y === committee.year ? 'bg-ink text-white' : 'border border-line bg-sheet'}`}
                  >
                    {y}
                  </Link>
                ))}
              </nav>
            )}
          </div>
          {committee.members.length === 0 ? <p className="text-muted">The committee list will be added soon.</p> : (
            <ul className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
              {committee.members.map((m) => (
                <li key={m.id} className="home-card grid p-5">
                  <span className="font-bold">{m.name}</span>
                  <span className="text-sm text-muted">{m.position}</span>
                </li>
              ))}
            </ul>
          )}
        </section>
      </Page>
    </>
  )
}
