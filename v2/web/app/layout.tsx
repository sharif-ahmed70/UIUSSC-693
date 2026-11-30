import type { Metadata, Viewport } from 'next'
import { Inter } from 'next/font/google'
import { SiteFooter, SiteHeader } from '@/components/SiteChrome'
import './globals.css'

const inter = Inter({ subsets: ['latin'], display: 'swap', variable: '--font-inter' })

const description =
  'United International University Social Services Club connects students through volunteering, donation drives, blood donation support and community service.'

export const metadata: Metadata = {
  title: { default: 'UIUSSC | United International University Social Services Club', template: '%s | UIUSSC' },
  description,
  openGraph: { title: 'UIUSSC | United International University Social Services Club', description, type: 'website' },
}

export const viewport: Viewport = { width: 'device-width', initialScale: 1, themeColor: '#151312' }

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={inter.variable}>
      <body className="flex min-h-dvh flex-col">
        <SiteHeader />
        <div className="flex-1">{children}</div>
        <SiteFooter />
      </body>
    </html>
  )
}
