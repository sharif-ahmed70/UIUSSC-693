import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import ImpactOverviewCards from '@/components/impact/ImpactOverviewCards'
import { ImpactCategoryPanel, ImpactDepartmentPanel, ImpactSdgPanel, ImpactVolunteerPanel } from '@/components/impact/ImpactContributionPanels'
import { getAdvisorImpactSummary } from '@/features/impact/analytics-queries'

type Props = { searchParams: Promise<{ year?: string }> }

export default async function AdvisorImpactSummaryPage({ searchParams }: Props){
  const params = await searchParams
  const parsedYear = Number(params.year ?? new Date().getFullYear())
  const year = Number.isInteger(parsedYear) && parsedYear >= 2000 && parsedYear <= 2200 ? parsedYear : new Date().getFullYear()
  const data = await getAdvisorImpactSummary(year)
  if(!data) notFound()
  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-4 xl:flex-row xl:justify-between"><AdminHeader eyebrow="Advisor Reporting" title="UIUSSC Annual Impact Summary" description={`Verified social impact and volunteer engagement for ${year}.`} /><div className="flex flex-wrap gap-2"><Link href={`/admin/impact/dashboard?year=${year}`} className={button}>Dashboard</Link><a href={`/admin/impact/export?year=${year}&status=trusted&format=pdf`} className={button}>Export PDF</a><a href={`/admin/impact/export?year=${year}&status=trusted&format=excel`} className={button}>Export Excel</a></div></div>
      <form method="get" className="flex max-w-md items-end gap-3 rounded-md border border-slate-200 bg-white p-4 shadow-sm"><label className="grid flex-1 gap-1 text-sm font-bold text-uiussc-charcoal">Reporting year<input type="number" name="year" min="2000" max="2200" defaultValue={year} className="min-h-11 rounded-md border border-slate-200 px-3 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20" /></label><button type="submit" className="min-h-11 rounded-md bg-uiussc-charcoal px-4 text-sm font-extrabold text-white">View</button></form>
      <ImpactOverviewCards overview={data.overview} />
      <ImpactVolunteerPanel contribution={data.volunteerContribution} />
      <div className="grid gap-6 xl:grid-cols-2"><ImpactCategoryPanel rows={data.categorySummary} /><ImpactSdgPanel rows={data.sdgSummary} /></div>
      <ImpactDepartmentPanel rows={data.departmentContribution} />
      <section className="rounded-md border border-slate-200 bg-white p-5 text-sm leading-7 text-slate-600 shadow-sm"><h2 className="text-xl font-extrabold text-uiussc-charcoal">Reporting Note</h2><p className="mt-3">This summary uses verified and published impact records. Volunteer contribution is calculated from existing attendance, event duties, and completed task data. It intentionally excludes member rankings, KPI scores, performance reviews, donor identities, and private operational records.</p></section>
    </div>
  )
}

const button = 'inline-flex min-h-11 items-center rounded-md border border-slate-200 bg-white px-4 py-2 text-sm font-extrabold text-uiussc-charcoal hover:border-uiussc-orange hover:text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'

