import Link from 'next/link'
import EmptyAdminState from '@/components/admin/EmptyAdminState'
import ProgressBar from '@/components/admin/ProgressBar'
import MyTaskPerformanceCard from '@/components/event-checklists/MyTaskPerformanceCard'
import StatusBadge from '@/components/admin/StatusBadge'
import { getEventChecklistSummaries } from '@/features/event-checklists/queries'
import { getMyTaskPerformance } from '@/features/event-execution/queries'
import { formatEventDate } from '@/lib/date'

export default async function StaffEventChecklistsPage(){
  const [checklists, performance] = await Promise.all([getEventChecklistSummaries(), getMyTaskPerformance()])

  return (
    <div className="space-y-6">
      <section className="rounded-md bg-uiussc-charcoal p-6 text-white shadow-xl shadow-slate-900/10">
        <p className="text-xs font-bold uppercase tracking-[0.18em] text-uiussc-orange">Corporate Event Workflow</p>
        <h1 className="mt-3 text-3xl font-extrabold">Event Checklists</h1>
        <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">Track the complete event plan or focus on the tasks assigned to your department.</p>
      </section>

      {performance && <MyTaskPerformanceCard performance={performance} />}

      <section className="grid gap-4">
        {checklists.length === 0 ? <EmptyAdminState message="No published event checklists are visible for your current access." /> : checklists.map((checklist) => (
          <Link key={checklist.instanceId} href={`/staff/checklists/${checklist.eventId}`} className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5 transition hover:border-uiussc-orange">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <StatusBadge status={checklist.status} />
                <h2 className="mt-3 text-xl font-extrabold text-uiussc-charcoal">{checklist.eventTitle}</h2>
                <p className="mt-2 text-sm text-slate-600">{formatEventDate(checklist.eventDate)} · {checklist.location}</p>
              </div>
              <p className="text-sm font-extrabold text-uiussc-charcoal">{checklist.progressPercent}% completed</p>
            </div>
            <div className="mt-4"><ProgressBar value={checklist.progressPercent} label={`${checklist.approvedCount}/${checklist.taskCount} approved · ${checklist.submittedCount} awaiting review`} /></div>
          </Link>
        ))}
      </section>
    </div>
  )
}
