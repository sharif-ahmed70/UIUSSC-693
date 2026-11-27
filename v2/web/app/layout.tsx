import type { Metadata, Viewport } from 'next'
import { Anek_Bangla, Hind_Siliguri } from 'next/font/google'
import { SiteFooter, SiteHeader } from '@/components/SiteChrome'
import './globals.css'

const body = Hind_Siliguri({ subsets: ['bengali', 'latin'], weight: ['400', '500', '600', '700'], display: 'swap', variable: '--font-body' })
const head = Anek_Bangla({ subsets: ['bengali', 'latin'], weight: ['600', '700', '800'], display: 'swap', variable: '--font-head' })

export const metadata: Metadata = {
  title: { default: 'UIU Social Services Club', template: '%s | UIUSSC' },
  description: 'UIU-র শিক্ষার্থীদের স্বেচ্ছাসেবী ক্লাব: শীতবস্ত্র, রক্তদান সহায়তা আর সামাজিক ক্যাম্পেইন।',
}

export const viewport: Viewport = { width: 'device-width', initialScale: 1, themeColor: '#0f2238' }

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="bn" className={`${body.variable} ${head.variable}`}>
      <body className="flex min-h-dvh flex-col">
        <SiteHeader />
        <div className="flex-1">{children}</div>
        <SiteFooter />
      </body>
    </html>
  )
}
