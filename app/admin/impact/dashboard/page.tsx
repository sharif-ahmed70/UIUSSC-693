import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import ImpactDashboardFilters from '@/components/impact/ImpactDashboardFilters'
import ImpactEventPerformanceTable from '@/components/impact/ImpactEventPerformanceTable'
import ImpactOverviewCards from '@/components/impact/ImpactOverviewCards'
import ImpactTrendChart from '@/components/impact/ImpactTrendChart'
import { ImpactCategoryPanel, ImpactDepartmentPanel, ImpactSdgPanel, ImpactVolunteerPanel } from '@/components/impact/ImpactContributionPanels'
import { impactDashboardFiltersSchema } from '@/features/impact/analytics-schemas'
import { getImpactAnalytics } from '@/features/impact/analytics-queries'

type Props = { searchParams: Promise<{ year?: string; month?: string; categoryId?: string; status?: string }> }

export default async function ImpactAnalyticsDashboard({ searchParams }: Props){
  const params = await searchParams
  const parsed = impactDashboardFiltersSchema.safeParse({ year: params.year ?? new Date().getFullYear(), month: params.month, categoryId: params.categoryId, status: params.status ?? 'trusted' })
  const filters = parsed.success ? parsed.data : { year: new Date().getFullYear(), month: null, categoryId: null, status: 'trusted' as const }
  const data = await getImpactAnalytics(filters)
  if(!data) notFound()
  const exportQuery = new URLSearchParams({ year: String(data.filters.year), status: data.filters.status })
  if(data.filters.month) exportQuery.set('month', String(data.filters.month))
  if(data.filters.categoryId) exportQuery.set('categoryId', data.filters.categoryId)

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 xl:flex-row xl:items-start xl:justify-between"><AdminHeader eyebrow="Confidential Impact Analytics" title="Impact Dashboard" description="Verified social-impact outcomes and operational contribution for Core Panel reporting." /><div className="flex flex-wrap gap-2"><Link href="/admin/impact" className={secondaryButton}>Manage records</Link><Link href={`/admin/impact/advisor-summary?year=${data.filters.year}`} className={secondaryButton}>Advisor summary</Link><a href={`/admin/impact/export?${exportQuery}&format=pdf`} className={primaryButton}>Export PDF</a><a href={`/admin/impact/export?${exportQuery}&format=excel`} className={secondaryButton}>Export Excel</a></div></div>
      <ImpactDashboardFilters data={data} />
      <ImpactOverviewCards overview={data.overview} />
      <ImpactTrendChart trend={data.monthlyTrend} />
      <ImpactEventPerformanceTable events={data.events} />
      <div className="grid gap-6 xl:grid-cols-2"><ImpactSdgPanel rows={data.sdgSummary} /><ImpactCategoryPanel rows={data.categorySummary} /></div>
      <ImpactVolunteerPanel contribution={data.volunteerContribution} />
      <ImpactDepartmentPanel rows={data.departmentContribution} />
    </div>
  )
}

const primaryButton = 'inline-flex min-h-11 items-center rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white hover:bg-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const secondaryButton = 'inline-flex min-h-11 items-center rounded-md border border-slate-200 bg-white px-4 py-2 text-sm font-extrabold text-uiussc-charcoal hover:border-uiussc-orange hover:text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'

