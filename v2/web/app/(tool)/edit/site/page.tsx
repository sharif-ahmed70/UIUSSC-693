import Link from 'next/link'
import { requireEditor } from '@/lib/editor'
import { getCommittee, getSettings } from '@/lib/content'
import { Notice } from '@/components/ui'
import { SiteForms } from './SiteForms'

export const dynamic = 'force-dynamic'

export default async function EditSite({ searchParams }: { searchParams: Promise<{ year?: string }> }) {
  const { year } = await searchParams
  const { isEditor } = await requireEditor('/edit/site')
  if (!isEditor) return <Notice tone="blood">This page is for the club’s content editors only.</Notice>
  const [settings, committee] = await Promise.all([getSettings(), getCommittee(year ? Number(year) : undefined)])
  return (
    <section className="grid gap-5">
      <Link href="/edit" className="text-[15px] underline underline-offset-4">← Editor home</Link>
      <h1 className="text-3xl font-bold">Site details and committee</h1>
      <SiteForms settings={settings} committee={committee} />
    </section>
  )
}
