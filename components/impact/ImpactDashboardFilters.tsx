import { impactMonths, impactStatusOptions } from '@/data/impact'
import type { ImpactAnalyticsData } from '@/features/impact/analytics-types'

const controlClass = 'min-h-11 rounded-md border border-slate-200 bg-white px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'

export default function ImpactDashboardFilters({ data }: { data: ImpactAnalyticsData }){
  const years = Array.from(new Set([data.filters.year, ...data.availableYears])).sort((a, b) => b - a)
  return (
    <form method="get" className="grid gap-3 rounded-md border border-slate-200 bg-white p-4 shadow-sm sm:grid-cols-2 xl:grid-cols-[repeat(4,minmax(0,1fr))_auto]">
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Year<select name="year" defaultValue={data.filters.year} className={controlClass}>{years.map((year) => <option key={year} value={year}>{year}</option>)}</select></label>
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Month<select name="month" defaultValue={data.filters.month ?? ''} className={controlClass}><option value="">All months</option>{impactMonths.map((month, index) => <option key={month} value={index + 1}>{month}</option>)}</select></label>
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Impact category<select name="categoryId" defaultValue={data.filters.categoryId ?? ''} className={controlClass}><option value="">All categories</option>{data.categories.map((category) => <option key={category.id} value={category.id}>{category.name}</option>)}</select></label>
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Record status<select name="status" defaultValue={data.filters.status} className={controlClass}>{impactStatusOptions.map((status) => <option key={status.value} value={status.value}>{status.label}</option>)}</select></label>
      <button type="submit" className="min-h-11 self-end rounded-md bg-uiussc-charcoal px-5 py-2 text-sm font-extrabold text-white hover:bg-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Apply filters</button>
    </form>
  )
}

