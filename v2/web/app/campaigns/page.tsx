import type { Metadata } from 'next'
import { campaignStatus, getCampaigns, type Campaign } from '@/lib/content'
import { CampaignCard, Display, Page, PageBanner } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'Campaigns' }

export default async function CampaignsPage() {
  const all = await getCampaigns()
  const groups: { title: string; items: Campaign[] }[] = [
    { title: 'Running now', items: all.filter((c) => campaignStatus(c) === 'running') },
    { title: 'Coming up', items: all.filter((c) => campaignStatus(c) === 'upcoming') },
    { title: 'Past campaigns', items: all.filter((c) => ['completed', 'ended'].includes(campaignStatus(c))) },
  ]
  return (
    <>
      <PageBanner label="Campaigns" title="Our campaigns">
        Dates, places and how to take part while a campaign runs. Results and photos at the same link when it ends.
      </PageBanner>
      <Page>
        {all.length === 0 && <p className="text-muted">No campaigns have been published yet.</p>}
        {groups.filter((g) => g.items.length > 0).map((g) => (
          <section key={g.title} className="grid gap-5">
            <Display as="h2" className="text-3xl">{g.title}</Display>
            <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">{g.items.map((c) => <CampaignCard key={c.id} c={c} />)}</div>
          </section>
        ))}
      </Page>
    </>
  )
}
