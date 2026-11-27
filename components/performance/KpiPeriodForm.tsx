import { createKpiPeriodAction } from '@/features/performance-kpi/actions'

export default function KpiPeriodForm(){
  return (
    <form action={createKpiPeriodAction} className="grid gap-3 rounded-md border border-slate-200 bg-white p-4 shadow-sm sm:grid-cols-2 xl:grid-cols-[1fr_auto_auto_auto]">
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Period name<input name="name" required minLength={3} maxLength={120} placeholder="Summer 2026 KPI Evaluation" className={controlClass} /></label>
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Start date<input name="startDate" type="date" required className={controlClass} /></label>
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">End date<input name="endDate" type="date" required className={controlClass} /></label>
      <button type="submit" className="min-h-11 self-end rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Create Period</button>
    </form>
  )
}

const controlClass = 'min-h-11 rounded-md border border-slate-200 px-3 py-2 font-normal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
