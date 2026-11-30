import Link from 'next/link'
import { Display, Page } from '@/components/content'

export default function NotFound() {
  return (
    <Page>
      <div className="grid gap-4">
        <p className="eyebrow">Error 404</p>
        <Display className="text-4xl">Page not found</Display>
        <p className="text-muted">The link is wrong, or the page has been removed.</p>
        <div className="flex flex-wrap gap-3">
          <Link href="/" className="rounded-md bg-ink px-5 py-2.5 text-sm font-bold text-white hover:bg-club">Go to home</Link>
          <Link href="/campaigns" className="rounded-md border border-line bg-sheet px-5 py-2.5 text-sm font-bold hover:border-club">See campaigns</Link>
        </div>
      </div>
    </Page>
  )
}
