import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import { campaignStatus, dateBn, getCampaign, getPhotos, getUpdates, mediaUrl, rangeBn } from '@/lib/content'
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
    <Page>
      <article className="grid gap-8">
        <header className="grid gap-3">
          <Link href="/campaigns" className="text-[15px] underline underline-offset-4">সব ক্যাম্পেইন</Link>
          <span><StatusChip c={c} /></span>
          <Display className="text-3xl sm:text-5xl">{c.title}</Display>
          <p className="prose-bn text-lg text-muted">{c.summary}</p>
        </header>

        {c.cover_path && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={mediaUrl(c.cover_path)} alt="" className="aspect-[16/9] w-full max-w-3xl rounded-xl object-cover" />
        )}

        {/* While it runs: when, where, how to take part, first. */}
        {live && (
          <section className="grid gap-5">
            <dl className="grid gap-3 rounded-xl bg-sheet p-5 sm:grid-cols-2">
              <div><dt className="text-sm text-muted">কবে</dt><dd className="text-lg font-semibold">{rangeBn(c.starts_on, c.ends_on)}</dd></div>
              <div><dt className="text-sm text-muted">কোথায়</dt><dd className="text-lg font-semibold">{c.location}</dd></div>
            </dl>
            {c.ways.length > 0 && (
              <div className="grid gap-3">
                <Display as="h2" className="text-2xl">কীভাবে অংশ নেবেন</Display>
                <ul className="grid gap-3 sm:grid-cols-3">
                  {c.ways.map((w) => (
                    <li key={w.title} className="grid content-start gap-2 rounded-xl border-2 border-club bg-sheet p-4">
                      <span className="text-lg font-bold">{w.title}</span>
                      <span className="prose-bn text-[15px]">{w.detail}</span>
                      {w.link && (
                        <a href={w.link} rel="noopener" className="justify-self-start rounded-lg bg-club px-4 py-2 font-semibold text-white hover:bg-[#9a3412]">
                          এখানে নাম দিন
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
          <section className="grid gap-4">
            <Display as="h2" className="text-2xl">ফলাফল</Display>
            {c.results.length > 0 && (
              <ul className="flex flex-wrap gap-x-10 gap-y-4">
                {c.results.map((r) => (
                  <li key={r.label} className="grid">
                    <span className="font-[family-name:var(--font-display)] text-5xl font-extrabold text-club">{r.value}</span>
                    <span className="text-muted">{r.label}</span>
                  </li>
                ))}
              </ul>
            )}
            {c.thanks_note && <p className="prose-bn text-lg">{c.thanks_note}</p>}
            <p className="text-[15px] text-muted">{rangeBn(c.starts_on, c.ends_on)}। {c.location}</p>
          </section>
        )}
        {status === 'ended' && (
          <p className="rounded-xl bg-sheet p-4">ক্যাম্পেইন শেষ হয়েছে। ফলাফল আর ছবি শিগগির এখানে যোগ হবে।</p>
        )}

        {photos.length > 0 && (
          <section className="grid gap-3">
            <Display as="h2" className="text-2xl">ছবি</Display>
            <ul className="grid grid-cols-2 gap-2 sm:grid-cols-3">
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
          <section className="grid gap-3">
            <Display as="h2" className="text-2xl">আপডেট</Display>
            <ol className="grid gap-4 border-l-2 border-line pl-4">
              {updates.map((u) => (
                <li key={u.id} className="grid gap-1">
                  <span className="text-sm text-muted">{dateBn(u.published_at ?? u.created_at)}</span>
                  <span className="font-semibold">{u.title}</span>
                  <p className="prose-bn text-[15px]">{u.body}</p>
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
  )
}
