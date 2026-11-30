import type { Metadata } from 'next'

export const metadata: Metadata = { robots: { index: false, follow: false } }

// Blood service, coordinator, donor link, login and editor: a narrow, phone-first column.
export default function ToolLayout({ children }: { children: React.ReactNode }) {
  return <main className="tool mx-auto max-w-xl px-4 pb-28 pt-8">{children}</main>
}
