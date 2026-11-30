'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { useEffect, useState } from 'react'

export const navItems = [
  { href: '/', label: 'Home' },
  { href: '/about', label: 'About' },
  { href: '/campaigns', label: 'Campaigns' },
  { href: '/updates', label: 'Updates' },
  { href: '/gallery', label: 'Gallery' },
]

export function Logo({ tagline = true }: { tagline?: boolean }) {
  return (
    <>
      <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-md bg-club text-sm font-bold text-white shadow-lg shadow-club/20">
        US
      </span>
      <span className="leading-tight">
        <span className="block text-lg font-extrabold tracking-wide text-white">UIUSSC</span>
        {tagline && <span className="hidden text-xs font-medium text-white/65 sm:block">Serving Humanity, Building Community</span>}
      </span>
    </>
  )
}

export function NavBar() {
  const pathname = usePathname()
  const [open, setOpen] = useState(false)
  useEffect(() => setOpen(false), [pathname])

  const active = (href: string) => (href === '/' ? pathname === '/' : pathname === href || pathname.startsWith(`${href}/`))

  return (
    <header className="sticky top-0 z-40 border-b border-white/10 bg-ink/95 text-white shadow-lg shadow-black/10 backdrop-blur-xl">
      <div className="mx-auto flex h-[4.5rem] max-w-6xl items-center gap-2 px-4 sm:px-6">
        <Link href="/" className="flex items-center gap-3 rounded-md">
          <Logo />
        </Link>

        <nav aria-label="Main" className="ml-auto hidden items-center gap-1 lg:flex">
          {navItems.map((n) => (
            <Link
              key={n.href}
              href={n.href}
              aria-current={active(n.href) ? 'page' : undefined}
              className={`relative rounded-md px-3 py-2 text-sm font-semibold transition after:absolute after:inset-x-3 after:bottom-0 after:h-0.5 after:origin-left after:rounded-full after:bg-club after:transition ${
                active(n.href) ? 'text-white after:scale-x-100' : 'text-white/70 after:scale-x-0 hover:text-white hover:after:scale-x-100'
              }`}
            >
              {n.label}
            </Link>
          ))}
          <Link href="/join" className="ml-2 rounded-md bg-club px-4 py-2 text-sm font-bold text-white shadow-lg shadow-club/20 transition hover:bg-club-hover">
            Join UIUSSC
          </Link>
        </nav>

        <Link
          href="/blood"
          className="ml-auto rounded-md bg-blood px-3.5 py-2 text-sm font-bold text-white shadow-lg shadow-blood/25 transition hover:bg-[#960f26] lg:ml-2"
        >
          Request Blood
        </Link>

        <button
          type="button"
          onClick={() => setOpen(!open)}
          aria-expanded={open}
          aria-controls="mobile-nav"
          className="rounded-md border border-white/20 px-3 py-2 text-sm font-semibold transition hover:bg-white/10 lg:hidden"
        >
          {open ? 'Close' : 'Menu'}
        </button>
      </div>

      {open && (
        <nav id="mobile-nav" aria-label="Main" className="border-t border-white/10 bg-ink lg:hidden">
          <div className="mx-auto flex max-w-6xl flex-col gap-1 px-4 py-4">
            {navItems.map((n) => (
              <Link
                key={n.href}
                href={n.href}
                aria-current={active(n.href) ? 'page' : undefined}
                className={`rounded-md px-3 py-3 text-sm font-semibold ${active(n.href) ? 'bg-white/10 text-white' : 'text-white/75 hover:bg-white/10 hover:text-white'}`}
              >
                {n.label}
              </Link>
            ))}
            <Link href="/join" className="mt-2 rounded-md bg-club px-4 py-3 text-center text-sm font-bold text-white">
              Join UIUSSC
            </Link>
          </div>
        </nav>
      )}
    </header>
  )
}
