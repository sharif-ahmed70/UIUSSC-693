import type { MemberKpiReview } from '@/features/performance-kpi/review-types'
import { formatEventDate } from '@/lib/date'

export default function PerformanceHistory({ review }: { review: MemberKpiReview }) {
  return (
    <div className="grid gap-5 xl:grid-cols-2">
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">KPI Trend</h2>
        <div className="mt-5 space-y-4">
          {review.trends.map((trend) => (
            <div key={trend.periodId}>
              <div className="flex items-center justify-between gap-3 text-sm">
                <span className="font-bold text-uiussc-charcoal">{trend.periodName}</span>
                <span className="font-extrabold text-uiussc-orange">{trend.finalScore.toFixed(1)}%</span>
              </div>
              <div className="mt-2 h-2 overflow-hidden rounded-full bg-slate-100">
                <div className="h-full rounded-full bg-uiussc-green" style={{ width: `${Math.min(100, trend.finalScore)}%` }} />
              </div>
              <p className="mt-1 text-xs text-slate-500">{trend.grade}</p>
            </div>
          ))}
        </div>
      </section>

      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Activity Timeline</h2>
        <div className="mt-4 space-y-3">
          {review.timeline.length === 0 ? (
            <p className="text-sm text-slate-500">No event task or duty activity was recorded in this period.</p>
          ) : review.timeline.map((item) => (
            <article key={item.eventId} className="border-l-2 border-uiussc-green pl-4">
              <p className="text-xs font-bold text-slate-500">{formatEventDate(item.eventDate)}</p>
              <h3 className="mt-1 font-extrabold text-uiussc-charcoal">{item.eventTitle}</h3>
              <p className="mt-1 text-sm text-slate-600">{item.role}</p>
              <p className="mt-2 text-xs font-semibold text-slate-500">
                {item.completedTasks} tasks completed, {item.approvedTasks} approved, {item.delayedTasks} delayed
              </p>
              <span className="mt-2 inline-flex rounded-full bg-emerald-100 px-2 py-1 text-xs font-bold text-emerald-800">
                {item.contributionStatus}
              </span>
            </article>
          ))}
        </div>
      </section>
    </div>
  )
}
