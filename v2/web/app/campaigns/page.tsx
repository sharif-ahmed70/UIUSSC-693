import type { Metadata } from 'next'
import { campaignStatus, getCampaigns, type Campaign } from '@/lib/content'
import { CampaignCard, Display, Page } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'ক্যাম্পেইন' }

export default async function CampaignsPage() {
  const all = await getCampaigns()
  const groups: { title: string; items: Campaign[] }[] = [
    { title: 'চলছে', items: all.filter((c) => campaignStatus(c) === 'running') },
    { title: 'আসছে', items: all.filter((c) => campaignStatus(c) === 'upcoming') },
    { title: 'আগের ক্যাম্পেইন', items: all.filter((c) => ['completed', 'ended'].includes(campaignStatus(c))) },
  ]
  return (
    <Page>
      <Display className="text-3xl sm:text-4xl">ক্যাম্পেইন</Display>
      {all.length === 0 && <p className="text-muted">এখনও কোনো ক্যাম্পেইন প্রকাশ হয়নি।</p>}
      {groups.filter((g) => g.items.length > 0).map((g) => (
        <section key={g.title} className="grid gap-4">
          <Display as="h2" className="text-2xl">{g.title}</Display>
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">{g.items.map((c) => <CampaignCard key={c.id} c={c} />)}</div>
        </section>
      ))}
    </Page>
  )
}
