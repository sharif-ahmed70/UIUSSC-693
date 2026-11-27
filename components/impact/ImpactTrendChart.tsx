import { impactMonths } from '@/data/impact'
import type { ImpactMonthlyTrend } from '@/features/impact/analytics-types'

export default function ImpactTrendChart({ trend }: { trend: ImpactMonthlyTrend[] }){
  const maxBeneficiaries = Math.max(1, ...trend.map((month) => month.beneficiaryCount))
  return (
    <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
      <div><h2 className="text-xl font-extrabold text-uiussc-charcoal">Yearly Impact Trend</h2><p className="mt-1 text-sm text-slate-600">Monthly beneficiaries with activity and volunteer engagement context.</p></div>
      <div className="mt-6 grid min-h-64 grid-cols-12 items-end gap-2" role="img" aria-label="Monthly impact trend based on server-side aggregation">
        {trend.map((month) => {
          const height = month.beneficiaryCount === 0 ? 3 : Math.max(8, Math.round((month.beneficiaryCount / maxBeneficiaries) * 100))
          return <div key={month.monthNumber} className="flex min-w-0 flex-col items-center justify-end gap-2"><div className="group relative flex h-48 w-full items-end justify-center"><div className="w-full max-w-10 rounded-t bg-emerald-600 transition hover:bg-uiussc-orange" style={{ height: `${height}%` }} aria-label={`${impactMonths[month.monthNumber - 1]}: ${month.beneficiaryCount} beneficiaries, ${month.eventsConducted} events, ${month.volunteerHours} volunteer hours`}><span className="sr-only">{month.beneficiaryCount} beneficiaries</span></div></div><span className="text-[10px] font-bold text-slate-500 sm:text-xs">{impactMonths[month.monthNumber - 1].slice(0, 3)}</span></div>
        })}
      </div>
      <div className="mt-5 grid gap-2 border-t border-slate-100 pt-4 text-sm sm:grid-cols-3"><Total label="Events" value={trend.reduce((sum, month) => sum + month.eventsConducted, 0)} /><Total label="Volunteer engagements" value={trend.reduce((sum, month) => sum + month.volunteerParticipation, 0)} /><Total label="Volunteer hours" value={trend.reduce((sum, month) => sum + month.volunteerHours, 0)} /></div>
    </section>
  )
}

function Total({ label, value }: { label: string; value: number }){ return <p className="text-slate-600"><span className="font-extrabold text-uiussc-charcoal">{value.toLocaleString()}</span> {label}</p> }

