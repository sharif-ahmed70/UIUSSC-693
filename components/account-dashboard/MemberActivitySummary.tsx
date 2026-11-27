import type { MemberActivitySummary as ActivitySummary } from '@/features/account-dashboard/types'

export default function MemberActivitySummary({ summary }: { summary: ActivitySummary }){
  const metrics = [
    { label: 'Events Participated', value: String(summary.eventsParticipated), empty: summary.eventsParticipated === 0 },
    { label: 'Attendance', value: summary.attendancePercentage === null ? 'Not recorded' : `${summary.attendancePercentage}%`, empty: summary.attendancePercentage === null },
    { label: 'Volunteer Activities', value: String(summary.volunteerActivities), empty: summary.volunteerActivities === 0 },
    { label: 'Certificates / Achievements', value: summary.achievements === null ? 'Not available yet' : String(summary.achievements), empty: summary.achievements === null },
  ]

  return (
    <section aria-labelledby="activity-summary-heading">
      <div>
        <p className="text-xs font-bold uppercase text-uiussc-green">My activity</p>
        <h2 id="activity-summary-heading" className="mt-1 text-2xl font-extrabold text-uiussc-navy">Activity summary</h2>
      </div>
      <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        {metrics.map((metric) => (
          <article key={metric.label} className="rounded-lg border border-slate-200 bg-white p-5 shadow-sm">
            <p className={`text-2xl font-extrabold ${metric.empty ? 'text-slate-500' : 'text-uiussc-navy'}`}>{metric.value}</p>
            <h3 className="mt-2 text-sm font-bold text-slate-600">{metric.label}</h3>
          </article>
        ))}
      </div>
      {summary.eventsParticipated === 0 && summary.volunteerActivities === 0 && (
        <p className="mt-4 rounded-md border border-emerald-200 bg-emerald-50 p-4 text-sm font-semibold text-emerald-900">No activities yet. Join your first UIUSSC event!</p>
      )}
    </section>
  )
}
