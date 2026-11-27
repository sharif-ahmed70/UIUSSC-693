import type { Metadata, Viewport } from 'next'
import Link from 'next/link'
import { Hind_Siliguri } from 'next/font/google'
import './globals.css'

const hind = Hind_Siliguri({ subsets: ['bengali', 'latin'], weight: ['400', '500', '600', '700'], display: 'swap' })

export const metadata: Metadata = {
  title: 'রক্ত চাই | UIUSSC',
  description: 'যাচাইকৃত UIU শিক্ষার্থীদের জন্য রক্তদাতা খোঁজার সেবা',
  robots: { index: false, follow: false },
}

export const viewport: Viewport = { width: 'device-width', initialScale: 1, themeColor: '#0f2238' }

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="bn" className={hind.className}>
      <body>
        <header className="bg-ink text-white">
          <div className="mx-auto flex max-w-xl items-center justify-between px-4 py-3">
            <Link href="/blood" className="text-lg font-bold">UIUSSC</Link>
            <span className="rounded-full bg-blood px-3 py-1 text-sm font-semibold">রক্ত চাই</span>
          </div>
        </header>
        <main className="mx-auto max-w-xl px-4 pb-28 pt-5">{children}</main>
      </body>
    </html>
  )
}
