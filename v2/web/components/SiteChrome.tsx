import Link from 'next/link'
import { getSettings } from '@/lib/content'

const nav = [
  { href: '/about', label: 'আমাদের কথা' },
  { href: '/campaigns', label: 'ক্যাম্পেইন' },
  { href: '/updates', label: 'আপডেট' },
  { href: '/gallery', label: 'গ্যালারি' },
  { href: '/join', label: 'যুক্ত হোন' },
]

export function SiteHeader() {
  return (
    <header className="sticky top-0 z-20 bg-ink text-white">
      <div className="mx-auto flex max-w-5xl items-center gap-3 px-4 py-3">
        <Link href="/" className="font-[family-name:var(--font-display)] text-xl font-bold tracking-wide">UIUSSC</Link>
        <nav aria-label="প্রধান মেনু" className="ml-6 hidden gap-5 md:flex">
          {nav.map((n) => <Link key={n.href} href={n.href} className="text-[15px] text-white/85 hover:text-white">{n.label}</Link>)}
        </nav>
        <Link href="/blood" className="ml-auto rounded-full bg-blood px-4 py-1.5 text-[15px] font-semibold hover:bg-[#960f26]">
          রক্ত চাই
        </Link>
        <details className="relative md:hidden">
          <summary className="grid h-10 w-10 cursor-pointer list-none place-items-center rounded-md border border-white/25" aria-label="মেনু খুলুন">
            <span aria-hidden="true" className="text-xl leading-none">☰</span>
          </summary>
          <nav aria-label="প্রধান মেনু" className="absolute right-0 top-12 grid w-56 rounded-lg bg-sheet p-2 text-ink shadow-lg">
            {nav.map((n) => <Link key={n.href} href={n.href} className="rounded-md px-3 py-2.5 hover:bg-ground">{n.label}</Link>)}
          </nav>
        </details>
      </div>
    </header>
  )
}

export async function SiteFooter() {
  const s = await getSettings()
  return (
    <footer className="mt-12 bg-ink text-white/80">
      <div className="mx-auto grid max-w-5xl gap-4 px-4 py-8 text-[15px] sm:grid-cols-2">
        <div className="grid gap-1">
          <p className="font-[family-name:var(--font-display)] text-lg font-bold text-white">UIU Social Services Club</p>
          {s.office && <p>{s.office}</p>}
          {s.contact_email && <p>{s.contact_email}</p>}
          {s.contact_phone && <p className="tabular">{s.contact_phone}</p>}
        </div>
        <div className="flex flex-wrap gap-x-5 gap-y-2 sm:justify-end">
          {nav.map((n) => <Link key={n.href} href={n.href} className="hover:text-white">{n.label}</Link>)}
          {s.facebook_url && <a href={s.facebook_url} className="hover:text-white" rel="noopener">Facebook</a>}
          <Link href="/edit" className="hover:text-white">সম্পাদক</Link>
        </div>
      </div>
    </footer>
  )
}
