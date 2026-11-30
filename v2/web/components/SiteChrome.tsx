import Link from 'next/link'
import { getSettings } from '@/lib/content'
import { Logo, NavBar } from '@/components/NavBar'

export function SiteHeader() {
  return <NavBar />
}

const quickLinks = [
  { href: '/', label: 'Home' },
  { href: '/about', label: 'About' },
  { href: '/campaigns', label: 'Campaigns' },
  { href: '/updates', label: 'Updates' },
  { href: '/gallery', label: 'Gallery' },
]

const involvedLinks = [
  { href: '/join', label: 'Volunteer with us' },
  { href: '/join#donor', label: 'Become a blood donor' },
  { href: '/blood', label: 'Request blood' },
  { href: '/campaigns', label: 'Current campaigns' },
]

export async function SiteFooter() {
  const s = await getSettings()
  return (
    <footer className="mt-16 bg-ink text-white">
      <div className="bg-[radial-gradient(circle_at_top_left,rgba(255,101,0,0.16),transparent_28rem)]">
        <div className="mx-auto max-w-6xl px-4 py-10 sm:px-6">
          <div className="grid gap-8 md:grid-cols-[1.5fr_0.7fr_0.9fr_1fr]">
            <div>
              <div className="flex items-center gap-3">
                <Logo tagline={false} />
              </div>
              <p className="mt-4 font-bold">United International University Social Services Club</p>
              <p className="mt-2 max-w-md text-sm leading-6 text-white/70">
                {s.tagline || 'A student-led club for volunteering, donation drives, blood donation support and community service at UIU.'}
              </p>
            </div>

            <div>
              <h2 className="text-sm font-bold uppercase tracking-[0.16em] text-white/70">Quick links</h2>
              <div className="mt-4 grid gap-2">
                {quickLinks.map((l) => <Link key={l.href} href={l.href} className="text-sm text-white/70 transition hover:text-club">{l.label}</Link>)}
              </div>
            </div>

            <div>
              <h2 className="text-sm font-bold uppercase tracking-[0.16em] text-white/70">Get involved</h2>
              <div className="mt-4 grid gap-2">
                {involvedLinks.map((l) => <Link key={l.label} href={l.href} className="text-sm text-white/70 transition hover:text-club">{l.label}</Link>)}
              </div>
            </div>

            <div>
              <h2 className="text-sm font-bold uppercase tracking-[0.16em] text-white/70">Connect</h2>
              <div className="mt-4 grid gap-2 text-sm text-white/70">
                {s.facebook_url && <a href={s.facebook_url} rel="noopener" className="transition hover:text-club">Facebook</a>}
                {s.contact_email && <a href={`mailto:${s.contact_email}`} className="break-all transition hover:text-club">{s.contact_email}</a>}
                {s.contact_phone && <a href={`tel:${s.contact_phone.replace(/[^0-9+]/g, '')}`} className="tabular transition hover:text-club">{s.contact_phone}</a>}
                {s.office && <p>{s.office}</p>}
              </div>
            </div>
          </div>

          <div className="mt-10 flex flex-wrap items-center justify-between gap-3 border-t border-white/10 pt-5 text-sm text-white/50">
            <p>© {new Date().getFullYear()} UIUSSC. A student organisation of United International University, Bangladesh.</p>
            <Link href="/edit" className="transition hover:text-club">Editor login</Link>
          </div>
        </div>
      </div>
    </footer>
  )
}
