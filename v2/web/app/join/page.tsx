import type { Metadata } from 'next'
import Link from 'next/link'
import { campaignStatus, getCampaigns, getSettings } from '@/lib/content'
import { Display, Page, PageBanner } from '@/components/content'

export const dynamic = 'force-dynamic'
export const metadata: Metadata = { title: 'Join UIUSSC' }

export default async function JoinPage() {
  const [s, campaigns] = await Promise.all([getSettings(), getCampaigns()])
  const running = campaigns.filter((c) => campaignStatus(c) === 'running')
  return (
    <>
      <PageBanner label="Get involved" title="Join UIUSSC">
        Take part in a running campaign, volunteer on campaign days, or register as a blood donor.
      </PageBanner>
      <Page>
        <div className="grid gap-5 md:grid-cols-3">
          <section className="home-card grid content-start gap-3 p-6">
            <Display as="h2" className="text-2xl">Join a running campaign</Display>
            {running.length === 0 ? <p className="text-sm text-muted">No campaign is running right now. Keep an eye on the Updates page.</p> : (
              <ul className="grid gap-2">
                {running.map((c) => (
                  <li key={c.id}><Link href={`/campaigns/${c.slug}`} className="font-bold underline decoration-club decoration-2 underline-offset-4">{c.title}</Link></li>
                ))}
              </ul>
            )}
          </section>

          <section className="home-card grid content-start gap-3 p-6">
            <Display as="h2" className="text-2xl">Volunteer</Display>
            <p className="text-sm leading-6 text-muted">Give time on campaign days to collect, sort and distribute. No experience needed.</p>
            {s.volunteer_form_url
              ? <a href={s.volunteer_form_url} rel="noopener" className="justify-self-start rounded-md bg-club px-5 py-2.5 text-sm font-bold text-white hover:bg-club-hover">Volunteer form</a>
              : <p className="text-sm text-muted">Contact us using the details below.</p>}
          </section>

          <section id="donor" className="home-card grid content-start gap-3 border-t-4 border-t-blood p-6">
            <Display as="h2" className="text-2xl">Become a blood donor</Display>
            <p className="text-sm leading-6 text-muted">
              With your consent, only verified UIU students who need blood can see your number, one donor at a time.
              You can pause or remove yourself at any time.
            </p>
            {s.donor_form_url
              ? <a href={s.donor_form_url} rel="noopener" className="justify-self-start rounded-md bg-blood px-5 py-2.5 text-sm font-bold text-white hover:bg-[#960f26]">Donor form</a>
              : <p className="text-sm text-muted">Contact the blood team using the details below.</p>}
          </section>
        </div>

        <section className="relative overflow-hidden rounded-[1.1rem] bg-ink p-6 text-white sm:p-8">
          <div className="subtle-grid absolute inset-0 opacity-40" aria-hidden="true" />
          <div className="relative grid gap-3">
            <p className="eyebrow on-dark">Contact</p>
            <div className="grid gap-1 text-white/80">
              {s.office && <p>{s.office}</p>}
              {s.contact_email && <p>Email: <a href={`mailto:${s.contact_email}`} className="underline decoration-club underline-offset-4">{s.contact_email}</a></p>}
              {s.contact_phone && <p className="tabular">Phone: <a href={`tel:${s.contact_phone.replace(/[^0-9+]/g, '')}`} className="underline decoration-club underline-offset-4">{s.contact_phone}</a></p>}
              {s.facebook_url && <p><a href={s.facebook_url} rel="noopener" className="underline decoration-club underline-offset-4">Facebook page</a></p>}
            </div>
          </div>
        </section>
      </Page>
    </>
  )
}
