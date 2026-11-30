import Link from 'next/link'
import { campaignStatus, daysLeft, formatRange, getCampaigns, getSettings, getUpdates, mediaUrl } from '@/lib/content'
import { CampaignCard, Display, SectionHead, StatusChip, UpdateRow } from '@/components/content'

export const dynamic = 'force-dynamic'

const values = [
  { title: 'Compassion', text: 'We approach people and communities with empathy, respect and care.' },
  { title: 'Responsibility', text: 'We plan and serve with accountability to students, partners and the people we help.' },
  { title: 'Collaboration', text: 'We work across departments, with volunteers, alumni and community partners.' },
  { title: 'Impact', text: 'We focus on programs that make a practical, measurable difference.' },
]

const services = [
  { title: 'Blood Donation Support', text: 'Campus donation camps, and a donor service that helps UIU students find blood in an emergency.', href: '/blood' },
  { title: 'Relief & Donation Drives', text: 'Collecting and distributing winter clothes, blankets and emergency supplies.', href: '/campaigns' },
  { title: 'Community Campaigns', text: 'Awareness and support programs where students do the work themselves.', href: '/campaigns' },
]

export default async function Home() {
  const [settings, campaigns, updates] = await Promise.all([getSettings(), getCampaigns(), getUpdates({ limit: 4 })])
  const running = campaigns.filter((c) => campaignStatus(c) === 'running')
  const upcoming = campaigns.filter((c) => campaignStatus(c) === 'upcoming')
  const done = campaigns.filter((c) => campaignStatus(c) === 'completed' && c.results.length > 0).slice(0, 3)
  const lead = running[0] ?? upcoming[0]
  const more = [...running, ...upcoming].filter((c) => c.id !== lead?.id)

  return (
    <main>
      {/* Hero */}
      <section className="relative overflow-hidden bg-ink text-white">
        <div className="subtle-grid absolute inset-0 opacity-70" aria-hidden="true" />
        <div
          aria-hidden="true"
          className="absolute inset-0 bg-[radial-gradient(circle_at_72%_22%,rgba(47,168,79,0.22),transparent_22rem),radial-gradient(circle_at_95%_100%,rgba(255,101,0,0.35),transparent_26rem),linear-gradient(90deg,rgba(21,19,18,0.96),rgba(22,27,42,0.85)_50%,rgba(21,19,18,0.6))]"
        />
        <div className="relative mx-auto grid max-w-6xl gap-10 px-4 pb-16 pt-12 sm:px-6 md:grid-cols-[1.05fr_0.95fr] md:items-center md:pb-20 md:pt-16">
          <div>
            <p className="font-[family-name:var(--font-display)] text-lg italic text-white/80">Serving Humanity, Building Community</p>
            <p className="eyebrow on-dark mt-4">Student-led social impact at UIU</p>
            <Display className="mt-4 max-w-3xl text-4xl leading-[1.06] sm:text-5xl lg:text-[3.65rem]">
              United International University <span className="text-club">Social Services Club.</span>
            </Display>
            <p className="mt-5 max-w-2xl leading-7 text-white/78">
              {settings.tagline || 'UIUSSC connects students with volunteer work, donation drives, blood donation support and community service.'}
            </p>
            <div className="mt-6 grid max-w-lg grid-cols-2 gap-3">
              <div className="rounded-lg border border-white/12 bg-white/10 p-3 backdrop-blur">
                <p className="text-xl font-black">{campaigns.length}</p>
                <p className="mt-1 text-xs font-bold uppercase tracking-[0.12em] text-white/65">Campaigns</p>
              </div>
              <div className="rounded-lg border border-white/12 bg-white/10 p-3 backdrop-blur">
                <p className="text-xl font-black">{running.length}</p>
                <p className="mt-1 text-xs font-bold uppercase tracking-[0.12em] text-white/65">Running now</p>
              </div>
            </div>
            <div className="mt-7 flex flex-col gap-3 sm:flex-row sm:items-center">
              <Link href="/join" className="inline-flex min-h-12 items-center justify-center rounded-md bg-club px-6 py-3 text-sm font-extrabold text-white shadow-xl shadow-black/20 transition hover:-translate-y-0.5 hover:bg-club-hover">
                Join as a Volunteer
              </Link>
              <Link href="/campaigns" className="inline-flex min-h-12 items-center justify-center rounded-md border border-white/25 px-6 py-3 text-sm font-extrabold transition hover:-translate-y-0.5 hover:bg-white/10">
                Explore Campaigns
              </Link>
              <Link href="/join#donor" className="inline-flex min-h-12 items-center justify-center text-sm font-bold underline decoration-club decoration-2 underline-offset-8 transition hover:text-club">
                Become a Blood Donor
              </Link>
            </div>
          </div>

          <div className="md:justify-self-end">
            <div className="home-card max-w-md overflow-hidden text-ink">
              {lead ? (
                <>
                  <div className="relative h-40 overflow-hidden bg-[linear-gradient(135deg,#161b2a,#ff6500)]">
                    {lead.cover_path && (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img src={mediaUrl(lead.cover_path)} alt="" className="h-full w-full object-cover" />
                    )}
                    <span className="absolute left-4 top-4"><StatusChip c={lead} /></span>
                  </div>
                  <div className="p-5">
                    <Display as="h2" className="text-2xl">{lead.title}</Display>
                    <div className="mt-3 grid gap-1 text-sm font-semibold text-muted">
                      <p>{formatRange(lead.starts_on, lead.ends_on)}</p>
                      <p>{lead.location}</p>
                    </div>
                    {lead.ways.length > 0 && (
                      <p className="mt-3 text-sm leading-6 text-muted">How to help: {lead.ways.map((w) => w.title).join(', ')}</p>
                    )}
                    <div className="mt-5 flex flex-wrap items-center gap-4">
                      <Link href={`/campaigns/${lead.slug}`} className="inline-flex min-h-11 items-center justify-center rounded-md bg-ink px-5 py-2.5 text-sm font-bold text-white transition hover:bg-club">
                        How to take part
                      </Link>
                      {campaignStatus(lead) === 'running' && (
                        <span className="font-[family-name:var(--font-display)] text-xl font-bold text-club-ink">{daysLeft(lead.ends_on)}</span>
                      )}
                    </div>
                  </div>
                </>
              ) : (
                <div className="p-6">
                  <span className="rounded-full bg-club-soft px-3 py-1 text-xs font-extrabold uppercase tracking-[0.14em] text-club-ink">UIUSSC Impact</span>
                  <Display as="h2" className="mt-5 text-2xl">Programs coming soon</Display>
                  <p className="mt-4 text-sm leading-6 text-muted">Our next campaign will appear here as soon as it is announced.</p>
                  <Link href="/campaigns" className="mt-6 inline-flex min-h-11 items-center justify-center rounded-md bg-ink px-5 py-2.5 text-sm font-bold text-white transition hover:bg-club">
                    See past campaigns
                  </Link>
                </div>
              )}
            </div>
          </div>
        </div>
      </section>

      <div className="mx-auto grid max-w-6xl gap-20 px-4 py-16 sm:px-6">
        {/* Who we are */}
        <section className="grid gap-10 md:grid-cols-[1.1fr_0.9fr] md:items-start">
          <div className="grid gap-5">
            <SectionHead label="Who we are" title="Students serving communities with purpose" />
            <p className="max-w-xl leading-7 text-muted">
              {settings.about?.split('\n')[0] ||
                'United International University Social Services Club is a student-led club for social welfare, humanitarian service, awareness programs and responsible volunteering.'}
            </p>
            <Link href="/about" className="inline-flex min-h-11 items-center justify-self-start rounded-md bg-ink px-5 py-2.5 text-sm font-bold text-white transition hover:bg-club">
              Discover UIUSSC
            </Link>
          </div>
          <ul className="grid gap-3 sm:grid-cols-2">
            {values.map((v) => (
              <li key={v.title} className="home-card p-5">
                <span className="block h-1 w-8 rounded-full bg-club" aria-hidden="true" />
                <p className="mt-3 font-bold">{v.title}</p>
                <p className="mt-1 text-sm leading-6 text-muted">{v.text}</p>
              </li>
            ))}
          </ul>
        </section>

        {/* Areas of service */}
        <section className="grid gap-8">
          <SectionHead label="Service focus" title="Our areas of service" />
          <ul className="grid gap-4 md:grid-cols-3">
            {services.map((s) => (
              <li key={s.title}>
                <Link href={s.href} className="home-card group grid h-full gap-3 p-6 transition hover:-translate-y-0.5">
                  <span className="grid h-10 w-10 place-items-center rounded-full bg-club-soft text-xl font-bold text-club-ink" aria-hidden="true">+</span>
                  <span className="text-lg font-bold group-hover:text-club-ink">{s.title}</span>
                  <span className="text-sm leading-6 text-muted">{s.text}</span>
                </Link>
              </li>
            ))}
          </ul>
        </section>

        {more.length > 0 && (
          <section className="grid gap-8">
            <SectionHead label="Campaigns" title="Also running and coming up" />
            <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
              {more.map((c) => <CampaignCard key={c.id} c={c} />)}
            </div>
          </section>
        )}

        {done.length > 0 && (
          <section className="grid gap-8">
            <SectionHead label="Our impact" title="What we have done" />
            <ul className="grid gap-4 md:grid-cols-3">
              {done.map((c) => (
                <li key={c.id}>
                  <Link href={`/campaigns/${c.slug}`} className="home-card grid h-full gap-4 p-6 transition hover:-translate-y-0.5">
                    <span className="font-bold">{c.title}</span>
                    <span className="grid gap-2">
                      {c.results.map((r) => (
                        <span key={r.label} className="flex items-baseline gap-2">
                          <span className="font-[family-name:var(--font-display)] text-3xl font-bold text-club-ink">{r.value}</span>
                          <span className="text-sm text-muted">{r.label}</span>
                        </span>
                      ))}
                    </span>
                  </Link>
                </li>
              ))}
            </ul>
          </section>
        )}

        {updates.length > 0 && (
          <section className="grid gap-6">
            <div className="flex flex-wrap items-end justify-between gap-3">
              <SectionHead label="Notices & news" title="Latest updates" />
              <Link href="/updates" className="text-sm font-bold underline decoration-club decoration-2 underline-offset-4">All updates</Link>
            </div>
            <ul className="home-card grid divide-y divide-line p-2">{updates.map((u) => <UpdateRow key={u.id} u={u} />)}</ul>
          </section>
        )}
      </div>

      {/* Get involved */}
      <section className="relative overflow-hidden bg-ink text-white">
        <div className="subtle-grid absolute inset-0 opacity-50" aria-hidden="true" />
        <div className="absolute inset-0 bg-[radial-gradient(circle_at_15%_20%,rgba(255,101,0,0.25),transparent_26rem)]" aria-hidden="true" />
        <div className="relative mx-auto grid max-w-6xl gap-8 px-4 py-14 sm:px-6 md:grid-cols-[1fr_auto] md:items-center">
          <div className="grid gap-3">
            <p className="eyebrow on-dark">Get involved</p>
            <Display as="h2" className="text-3xl sm:text-4xl">Give your time, your blood or your support.</Display>
            <p className="max-w-xl text-white/75">Volunteer at a campaign, donate to a drive, or register as a blood donor for UIU students in need.</p>
          </div>
          <div className="flex flex-col gap-3 sm:flex-row">
            <Link href="/join" className="inline-flex min-h-12 items-center justify-center rounded-md bg-club px-6 py-3 text-sm font-extrabold transition hover:bg-club-hover">
              Join UIUSSC
            </Link>
            <Link href="/join#donor" className="inline-flex min-h-12 items-center justify-center rounded-md border border-white/25 px-6 py-3 text-sm font-extrabold transition hover:bg-white/10">
              Become a donor
            </Link>
          </div>
        </div>
      </section>
    </main>
  )
}
