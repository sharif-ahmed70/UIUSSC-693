import type { DepartmentPerformance, PerformanceDashboardSummary } from '@/features/performance-kpi/review-types'

export default function PerformanceOverview({
  summary,
  departments,
}: {
  summary: PerformanceDashboardSummary
  departments: DepartmentPerformance[]
}) {
  const cards = [
    ['Total Evaluated Members', summary.totalEvaluated.toLocaleString()],
    ['Average KPI Score', `${summary.averageScore.toFixed(1)}%`],
    ['Excellent Performers', summary.excellentPerformers.toLocaleString()],
    ['Performance Review Required', summary.reviewRequired.toLocaleString()],
  ]

  return (
    <div className="space-y-5">
      <section aria-label="Performance summary" className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        {cards.map(([label, value]) => (
          <article key={label} className="rounded-md border border-slate-200 bg-white p-4 shadow-sm">
            <p className="text-xs font-bold uppercase text-slate-500">{label}</p>
            <p className="mt-2 text-2xl font-extrabold text-uiussc-charcoal">{value}</p>
          </article>
        ))}
      </section>

      <section className="overflow-hidden rounded-md border border-slate-200 bg-white shadow-sm">
        <div className="border-b border-slate-200 px-4 py-4">
          <h2 className="text-lg font-extrabold text-uiussc-charcoal">Department Performance</h2>
          <p className="mt-1 text-sm text-slate-500">Aggregated only from calculated evaluations in the selected period.</p>
        </div>
        {departments.length === 0 ? (
          <p className="p-6 text-sm font-semibold text-slate-500">No department evaluations are available for this period.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[760px] text-left text-sm">
              <thead className="bg-slate-50 text-xs font-extrabold uppercase text-slate-500">
                <tr>
                  <th className="px-4 py-3">Department</th><th className="px-4 py-3">Members</th>
                  <th className="px-4 py-3">Average KPI</th><th className="px-4 py-3">Task Score</th>
                  <th className="px-4 py-3">Attendance Score</th><th className="px-4 py-3">Review Required</th>
                </tr>
              </thead>
              <tbody>
                {departments.map((department) => (
                  <tr key={department.departmentId ?? department.departmentName} className="border-t border-slate-100">
                    <td className="px-4 py-3 font-bold text-uiussc-charcoal">{department.departmentName}</td>
                    <td className="px-4 py-3 text-slate-600">{department.memberCount}</td>
                    <td className="px-4 py-3 font-bold text-uiussc-charcoal">{department.averageScore.toFixed(1)}%</td>
                    <td className="px-4 py-3 text-slate-600">{department.taskScore.toFixed(1)} / 40</td>
                    <td className="px-4 py-3 text-slate-600">{department.attendanceScore.toFixed(1)} / 40</td>
                    <td className="px-4 py-3">
                      <span className={department.reviewRequired > 0 ? reviewBadge : clearBadge}>{department.reviewRequired}</span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </div>
  )
}

const reviewBadge = 'inline-flex rounded-full bg-amber-100 px-2.5 py-1 text-xs font-extrabold text-amber-800'
const clearBadge = 'inline-flex rounded-full bg-emerald-100 px-2.5 py-1 text-xs font-extrabold text-emerald-800'
