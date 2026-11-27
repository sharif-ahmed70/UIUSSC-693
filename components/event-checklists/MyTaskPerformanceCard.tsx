import AdminStatCard from '@/components/admin/AdminStatCard'
import type { MyTaskPerformance } from '@/features/event-execution/types'

export default function MyTaskPerformanceCard({ performance }: { performance: MyTaskPerformance }){
  const averageHours = Math.round((performance.averageCompletionSeconds / 3600) * 10) / 10
  return (
    <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
      <h2 className="text-xl font-extrabold text-uiussc-charcoal">My task performance</h2>
      <p className="mt-1 text-sm text-slate-600">Raw execution data for future KPI reporting. No KPI score is calculated yet.</p>
      <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        <AdminStatCard label="Assigned tasks" value={performance.assignedTasks} />
        <AdminStatCard label="Completed tasks" value={performance.completedTasks} />
        <AdminStatCard label="Late tasks" value={performance.lateTasks} />
        <AdminStatCard label="Revision tasks" value={performance.revisionRequiredTasks} />
        <AdminStatCard label="Average completion (hours)" value={averageHours} />
        <AdminStatCard label="Approval rate (%)" value={performance.approvalRate} />
      </div>
    </section>
  )
}
