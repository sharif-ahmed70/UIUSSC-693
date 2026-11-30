import type { Metadata } from 'next'
import Link from 'next/link'
import { getCampaigns, getPhotos, mediaUrl } from '@/lib/content'
import { Display, Page, PageBanner } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'Gallery' }

export default async function GalleryPage() {
  const [campaigns, photos] = await Promise.all([getCampaigns(), getPhotos()])
  const albums = campaigns
    .map((c) => ({ c, photos: photos.filter((p) => p.campaign_id === c.id) }))
    .filter((a) => a.photos.length > 0)
  const loose = photos.filter((p) => !p.campaign_id)

  return (
    <>
      <PageBanner label="Gallery" title="Moments from our work" />
      <Page>
        {albums.length === 0 && loose.length === 0 && <p className="text-muted">No photos have been added yet.</p>}
        {albums.map(({ c, photos: ps }) => (
          <section key={c.id} className="grid gap-4">
            <div className="flex items-baseline justify-between gap-3">
              <Display as="h2" className="text-3xl">{c.title}</Display>
              <Link href={`/campaigns/${c.slug}`} className="shrink-0 text-sm font-bold underline decoration-club decoration-2 underline-offset-4">Campaign</Link>
            </div>
            <PhotoGrid photos={ps} />
          </section>
        ))}
        {loose.length > 0 && (
          <section className="grid gap-4">
            <Display as="h2" className="text-3xl">Other photos</Display>
            <PhotoGrid photos={loose} />
          </section>
        )}
      </Page>
    </>
  )
}

function PhotoGrid({ photos }: { photos: { id: string; path: string; caption: string | null }[] }) {
  return (
    <ul className="grid grid-cols-2 gap-3 sm:grid-cols-4">
      {photos.map((p) => (
        <li key={p.id}>
          <a href={mediaUrl(p.path)}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={mediaUrl(p.path)} alt={p.caption ?? ''} loading="lazy" className="aspect-square w-full rounded-lg object-cover transition hover:opacity-90" />
          </a>
        </li>
      ))}
    </ul>
  )
}
