import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import ImpactQualityDashboard from '@/components/impact/ImpactQualityDashboard'
import { getImpactQualityDashboard } from '@/features/impact/quality-queries'

type Props = { searchParams: Promise<{ year?: string }> }

export default async function ImpactQualityPage({ searchParams }: Props){
  const params = await searchParams
  const parsedYear = Number(params.year)
  const year = Number.isInteger(parsedYear) && parsedYear >= 2000 && parsedYear <= 2200 ? parsedYear : new Date().getFullYear()
  const data = await getImpactQualityDashboard(year)
  if(!data) notFound()

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 xl:flex-row xl:items-start xl:justify-between">
        <AdminHeader eyebrow="Confidential Impact Governance" title="Impact Data Quality" description="Review completeness, resolve missing records, govern corrections, and control annual reporting readiness." />
        <div className="flex flex-wrap gap-2"><Link href="/admin/impact" className={linkClass}>Manage records</Link><Link href="/admin/impact/dashboard" className={linkClass}>Analytics dashboard</Link></div>
      </div>
      <form className="flex max-w-sm gap-2" aria-label="Impact reporting year"><label className="grid flex-1 gap-1 text-sm font-bold text-uiussc-charcoal">Reporting year<input name="year" type="number" min="2000" max="2200" defaultValue={year} className="min-h-10 rounded-md border border-slate-200 px-3 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20" /></label><button type="submit" className="mt-6 min-h-10 rounded-md bg-uiussc-charcoal px-4 text-sm font-extrabold text-white hover:bg-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Apply</button></form>
      <ImpactQualityDashboard data={data} />
    </div>
  )
}

const linkClass = 'inline-flex min-h-11 items-center rounded-md border border-slate-200 bg-white px-4 py-2 text-sm font-extrabold text-uiussc-charcoal hover:border-uiussc-orange hover:text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
