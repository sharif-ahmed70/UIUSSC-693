import AdminStatCard from '@/components/admin/AdminStatCard'
import ProgressBar from '@/components/admin/ProgressBar'
import type { PositionReviewFoundation } from '@/features/performance-review/types'
import { formatEventDate } from '@/lib/date'

export default function PositionReviewSummary({ review }: { review: PositionReviewFoundation }){
  const averageHours = Math.round((review.taskPerformance.averageCompletionSeconds / 3600) * 10) / 10
  return (
    <div className="space-y-6">
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <p className="text-xs font-extrabold uppercase tracking-wide text-uiussc-orange">Read-only foundation</p>
        <h2 className="mt-2 text-2xl font-extrabold text-uiussc-charcoal">{review.positionName}</h2>
        <p className="mt-1 text-sm text-slate-600">{review.periodLabel} · {review.fromDate} to {review.toDate}</p>
        <p className="mt-3 text-sm text-slate-500">Attendance and task data are shown separately. No final KPI score or position decision is calculated.</p>
      </section>

      <section className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <AdminStatCard label="Attendance records" value={review.attendance.total} />
        <AdminStatCard label="Attendance rate (%)" value={review.attendance.attendanceRate} />
        <AdminStatCard label="Assigned tasks" value={review.taskPerformance.assignedTasks} />
        <AdminStatCard label="Events participated" value={review.contribution.eventsParticipated} />
        <AdminStatCard label="Approved tasks" value={review.taskPerformance.approvedTasks} />
        <AdminStatCard label="Delayed tasks" value={review.taskPerformance.delayedTasks} />
        <AdminStatCard label="Revision count" value={review.taskPerformance.revisionCount} />
        <AdminStatCard label="Average completion (hours)" value={averageHours} />
      </section>

      <section className="grid gap-4 md:grid-cols-2">
        <div className="rounded-md border border-slate-200 bg-white p-5">
          <h3 className="font-extrabold text-uiussc-charcoal">Attendance foundation</h3>
          <div className="mt-4"><ProgressBar value={review.attendance.attendanceRate} label={`${review.attendance.present} present · ${review.attendance.absent} absent`} /></div>
        </div>
        <div className="rounded-md border border-slate-200 bg-white p-5">
          <h3 className="font-extrabold text-uiussc-charcoal">Task foundation</h3>
          <div className="mt-4"><ProgressBar value={review.taskPerformance.approvalRate} label={`${review.taskPerformance.approvedTasks}/${review.taskPerformance.assignedTasks} approved`} /></div>
          <p className="mt-3 text-xs font-bold text-slate-500">Approved weight {review.taskPerformance.approvedWeight}/{review.taskPerformance.totalWeight}</p>
        </div>
      </section>

      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <h2 className="text-xl font-extrabold text-uiussc-charcoal">Member performance timeline</h2>
        <div className="mt-4 grid gap-3">
          {review.timeline.length === 0 ? <p className="text-sm text-slate-500">No checklist task history in this period.</p> : review.timeline.map((item) => (
            <article key={`${item.eventId}-${item.departmentName}`} className="rounded-md border border-slate-200 p-4">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div>
                  <h3 className="font-extrabold text-uiussc-charcoal">{item.eventTitle}</h3>
                  <p className="mt-1 text-sm text-slate-600">{formatEventDate(item.eventDate)} · {item.departmentName}</p>
                  <p className="mt-1 text-xs font-bold text-slate-500">{item.positionName} · {item.departmentRole.replaceAll('_', ' ')}</p>
                </div>
                <p className="text-sm font-extrabold text-uiussc-orange">{item.approvedTasks}/{item.assignedTasks} approved</p>
              </div>
              <p className="mt-3 text-xs font-bold text-slate-500">
                Completed {item.completedTasks} · Delayed {item.delayedTasks} · Rejected/revised {item.rejectedTasks} · Weight {item.approvedWeight}/{item.totalWeight}
              </p>
            </article>
          ))}
        </div>
      </section>
    </div>
  )
}
