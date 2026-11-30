import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import { campaignStatus, formatDate, formatRange, getCampaign, getPhotos, getUpdates, mediaUrl } from '@/lib/content'
import { Display, Page, StatusChip } from '@/components/content'

export const dynamic = 'force-dynamic'

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const c = await getCampaign((await params).slug)
  return c ? { title: c.title, description: c.summary } : {}
}

export default async function CampaignPage({ params }: { params: Promise<{ slug: string }> }) {
  const c = await getCampaign((await params).slug)
  if (!c) notFound()
  const [updates, photos] = await Promise.all([getUpdates({ campaignId: c.id }), getPhotos(c.id)])
  const status = campaignStatus(c)
  const live = status === 'running' || status === 'upcoming'

  return (
    <>
      <section className="relative overflow-hidden bg-ink text-white">
        <div className="subtle-grid absolute inset-0 opacity-60" aria-hidden="true" />
        <div className="absolute inset-0 bg-[radial-gradient(circle_at_85%_15%,rgba(255,101,0,0.28),transparent_24rem)]" aria-hidden="true" />
        <header className="relative mx-auto grid max-w-6xl gap-4 px-4 py-12 sm:px-6 sm:py-16">
          <Link href="/campaigns" className="text-sm font-bold text-white/70 hover:text-club">← All campaigns</Link>
          <span><StatusChip c={c} /></span>
          <Display className="max-w-4xl text-4xl sm:text-5xl">{c.title}</Display>
          <p className="prose-text max-w-2xl text-lg text-white/75">{c.summary}</p>
        </header>
      </section>

      <Page>
        <article className="grid gap-12">
          {c.cover_path && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={mediaUrl(c.cover_path)} alt="" className="aspect-[16/9] w-full max-w-4xl rounded-[1.1rem] object-cover shadow-xl" />
          )}

          {/* While it runs: when, where, how to take part, first. */}
          {live && (
            <section className="grid gap-6">
              <dl className="home-card grid gap-4 p-6 sm:grid-cols-2">
                <div><dt className="eyebrow">When</dt><dd className="mt-1 text-lg font-bold">{formatRange(c.starts_on, c.ends_on)}</dd></div>
                <div><dt className="eyebrow">Where</dt><dd className="mt-1 text-lg font-bold">{c.location}</dd></div>
              </dl>
              {c.ways.length > 0 && (
                <div className="grid gap-4">
                  <Display as="h2" className="text-3xl">How to take part</Display>
                  <ul className="grid gap-4 sm:grid-cols-3">
                    {c.ways.map((w) => (
                      <li key={w.title} className="home-card grid content-start gap-3 border-t-4 border-t-club p-5">
                        <span className="text-lg font-bold">{w.title}</span>
                        <span className="prose-text text-[15px] text-muted">{w.detail}</span>
                        {w.link && (
                          <a href={w.link} rel="noopener" className="justify-self-start rounded-md bg-club px-4 py-2 text-sm font-bold text-white hover:bg-club-hover">
                            Sign up here
                          </a>
                        )}
                      </li>
                    ))}
                  </ul>
                </div>
              )}
            </section>
          )}

          {/* Afterwards: results, thanks and photos, at the same link. */}
          {status === 'completed' && (
            <section className="grid gap-5">
              <Display as="h2" className="text-3xl">Results</Display>
              {c.results.length > 0 && (
                <ul className="flex flex-wrap gap-x-12 gap-y-5">
                  {c.results.map((r) => (
                    <li key={r.label} className="grid">
                      <span className="font-[family-name:var(--font-display)] text-5xl font-bold text-club-ink">{r.value}</span>
                      <span className="text-muted">{r.label}</span>
                    </li>
                  ))}
                </ul>
              )}
              {c.thanks_note && <p className="prose-text text-lg">{c.thanks_note}</p>}
              <p className="text-sm font-semibold text-muted">{formatRange(c.starts_on, c.ends_on)} · {c.location}</p>
            </section>
          )}
          {status === 'ended' && (
            <p className="home-card p-5">This campaign has ended. Results and photos will be added here soon.</p>
          )}

          {photos.length > 0 && (
            <section className="grid gap-4">
              <Display as="h2" className="text-3xl">Photos</Display>
              <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3">
                {photos.map((p) => (
                  <li key={p.id} className="grid gap-1">
                    <a href={mediaUrl(p.path)}>
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={mediaUrl(p.path)} alt={p.caption ?? ''} loading="lazy" className="aspect-square w-full rounded-lg object-cover" />
                    </a>
                    {p.caption && <span className="text-sm text-muted">{p.caption}</span>}
                  </li>
                ))}
              </ul>
            </section>
          )}

          {updates.length > 0 && (
            <section className="grid gap-4">
              <Display as="h2" className="text-3xl">Updates</Display>
              <ol className="grid gap-5 border-l-2 border-club pl-5">
                {updates.map((u) => (
                  <li key={u.id} className="grid gap-1">
                    <span className="text-xs font-bold uppercase tracking-[0.12em] text-muted">{formatDate(u.published_at ?? u.created_at)}</span>
                    <span className="font-bold">{u.title}</span>
                    <p className="prose-text text-[15px]">{u.body}</p>
                    {u.photo_path && (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img src={mediaUrl(u.photo_path)} alt="" loading="lazy" className="mt-1 max-h-80 w-auto rounded-lg object-cover" />
                    )}
                  </li>
                ))}
              </ol>
            </section>
          )}
        </article>
      </Page>
    </>
  )
}
