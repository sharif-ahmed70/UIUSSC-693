import AdminStatCard from '@/components/admin/AdminStatCard'
import ProgressBar from '@/components/admin/ProgressBar'
import type { ChecklistProgress } from '@/features/event-execution/types'

export default function ChecklistProgressDashboard({ progress }: { progress: ChecklistProgress }){
  return (
    <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
      <h2 className="text-xl font-extrabold text-uiussc-charcoal">Department progress</h2>
      <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
        <AdminStatCard label="Total tasks" value={progress.totalTasks} />
        <AdminStatCard label="Approved" value={progress.approvedTasks} />
        <AdminStatCard label="Pending" value={progress.pendingTasks} />
        <AdminStatCard label="Delayed" value={progress.delayedTasks} />
        <AdminStatCard label="Revision required" value={progress.revisionRequiredTasks} />
      </div>
      <div className="mt-5"><ProgressBar value={progress.progressPercent} label="Overall approved progress" /></div>
      <div className="mt-5 grid gap-3 md:grid-cols-2">
        {progress.departments.map((department) => (
          <article key={department.departmentId} className="rounded-md border border-slate-200 p-4">
            <div className="flex items-center justify-between gap-3">
              <h3 className="font-extrabold text-uiussc-charcoal">{department.departmentName}</h3>
              <span className="text-sm font-extrabold text-uiussc-orange">{department.progressPercent}%</span>
            </div>
            <div className="mt-3"><ProgressBar value={department.progressPercent} label={`${department.approvedTasks}/${department.totalTasks} approved`} /></div>
            <p className="mt-3 text-xs font-bold text-slate-500">{department.pendingTasks} pending · {department.delayedTasks} delayed · {department.revisionRequiredTasks} revisions</p>
          </article>
        ))}
      </div>
    </section>
  )
}
