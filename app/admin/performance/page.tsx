import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import KpiMemberTable from '@/components/performance/KpiMemberTable'
import KpiPeriodForm from '@/components/performance/KpiPeriodForm'
import PerformanceOverview from '@/components/performance/PerformanceOverview'
import PerformanceGovernanceCenter from '@/components/performance/PerformanceGovernanceCenter'
import { getPerformanceKpiData } from '@/features/performance-kpi/queries'
import { getAdvisorPerformanceSummary, getPerformanceGovernanceDashboard } from '@/features/performance-kpi/governance-queries'
import { getPerformanceDashboardAnalytics } from '@/features/performance-kpi/review-queries'

type Props = { searchParams: Promise<{ search?: string; departmentId?: string; positionId?: string; periodId?: string }> }

export default async function PerformanceFoundationPage({ searchParams }: Props){
  const params = await searchParams
  const [data, analytics, governance, advisor] = await Promise.all([
    getPerformanceKpiData(params),
    getPerformanceDashboardAnalytics(params.periodId, params.departmentId),
    getPerformanceGovernanceDashboard(params.periodId),
    getAdvisorPerformanceSummary(new Date().getFullYear()),
  ])
  if(!data || !analytics || !governance) notFound()

  return (
    <div className="space-y-6">
      <AdminHeader title="KPI & Performance" description="Core Panel-only evaluation periods and server-calculated member performance snapshots." />
      {data.canManage && <KpiPeriodForm />}

      <section className="rounded-md border border-slate-200 bg-white p-4 shadow-sm">
        <div className="flex flex-col gap-3 lg:flex-row lg:items-end lg:justify-between">
          <div><p className="text-xs font-bold uppercase tracking-[0.14em] text-uiussc-orange">Evaluation Periods</p><h2 className="mt-1 text-xl font-extrabold text-uiussc-charcoal">{data.selectedPeriod?.name ?? 'No period created'}</h2>{data.selectedPeriod && <p className="mt-1 text-sm text-slate-500">{data.selectedPeriod.startDate} to {data.selectedPeriod.endDate} / {data.selectedPeriod.status}</p>}</div>
          {data.periods.length > 0 && <form method="get"><label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Period<select name="periodId" defaultValue={data.selectedPeriod?.id} className={controlClass}>{data.periods.map((period) => <option key={period.id} value={period.id}>{period.name}</option>)}</select></label><button type="submit" className="sr-only">Select period</button></form>}
        </div>
      </section>

      <PerformanceGovernanceCenter governance={governance} period={data.selectedPeriod} advisor={advisor} canManage={data.canManage} />

      <PerformanceOverview summary={analytics.summary} departments={analytics.departments} />

      <form method="get" className="grid gap-3 rounded-md border border-slate-200 bg-white p-4 sm:grid-cols-2 xl:grid-cols-[1fr_auto_auto_auto]">
        {data.selectedPeriod && <input type="hidden" name="periodId" value={data.selectedPeriod.id} />}
        <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Member search<input name="search" defaultValue={params.search ?? ''} placeholder="Name or student ID" className={controlClass} /></label>
        <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Department<select name="departmentId" defaultValue={params.departmentId ?? ''} className={controlClass}><option value="">All departments</option>{data.departments.map((department) => <option key={department.id} value={department.id}>{department.name}</option>)}</select></label>
        <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Position<select name="positionId" defaultValue={params.positionId ?? ''} className={controlClass}><option value="">All positions</option>{data.positions.map((position) => <option key={position.id} value={position.id}>{position.name}</option>)}</select></label>
        <button type="submit" className="min-h-11 self-end rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Search</button>
      </form>

      <div><p className="mb-3 text-sm font-bold text-slate-500">Showing {data.members.length} of {data.totalMembers} matching members.</p><KpiMemberTable members={data.members} evaluations={data.evaluations} period={data.selectedPeriod} canManage={data.canManage} /></div>
    </div>
  )
}

const controlClass = 'min-h-11 rounded-md border border-slate-200 px-3 py-2 font-normal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
