import Link from 'next/link'
import ProgressBar from '@/components/admin/ProgressBar'
import StatusBadge from '@/components/admin/StatusBadge'
import type { EventChecklist } from '@/features/event-checklists/types'
import { formatDisplayDate, formatEventDate } from '@/lib/date'

export default function EventChecklistOverview({ checklist }: { checklist: EventChecklist }){
  return (
    <div className="space-y-6">
      <section className="rounded-md bg-uiussc-charcoal p-6 text-white shadow-xl shadow-slate-900/10">
        <div className="flex flex-wrap items-center gap-2">
          <span className="rounded-md bg-uiussc-orange px-3 py-1 text-xs font-extrabold uppercase tracking-wide">Event Checklist</span>
          <StatusBadge status={checklist.checklistStatus} />
        </div>
        <h1 className="mt-3 text-3xl font-extrabold">{checklist.eventTitle}</h1>
        <p className="mt-3 text-sm text-slate-300">{formatEventDate(checklist.eventDate)} · {checklist.location}</p>
        <div className="mt-5 max-w-xl">
          <ProgressBar value={checklist.progressPercent} label={`${checklist.approvedCount} of ${checklist.taskCount} tasks approved`} />
        </div>
      </section>

      <section className="overflow-hidden rounded-md border border-slate-200 bg-white shadow-lg shadow-slate-900/5">
        <div className="border-b border-slate-200 px-5 py-4">
          <h2 className="text-xl font-extrabold text-uiussc-charcoal">Master checklist</h2>
          <p className="mt-1 text-sm text-slate-600">
            Panel members see the full checklist. Department members see only their department responsibilities.
          </p>
        </div>
        <div className="overflow-x-auto">
          <table className="min-w-full divide-y divide-slate-200 text-left text-sm">
            <thead className="bg-slate-50 text-xs uppercase tracking-wide text-slate-500">
              <tr>
                <th className="px-4 py-3">SL</th>
                <th className="px-4 py-3">Task</th>
                <th className="px-4 py-3">Department</th>
                <th className="px-4 py-3">Deadline</th>
                <th className="px-4 py-3">Status</th>
                <th className="px-4 py-3">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {checklist.tasks.map((task) => (
                <tr key={task.id}>
                  <td className="px-4 py-4 font-extrabold text-slate-500">{task.serialNumber}</td>
                  <td className="px-4 py-4">
                    <p className="font-extrabold text-uiussc-charcoal">{task.taskTitle}</p>
                    <p className="mt-1 max-w-md text-xs leading-5 text-slate-500">{task.taskDescription}</p>
                    <div className="mt-2 flex flex-wrap gap-2"><StatusBadge status={task.importanceLevel} /><span className="rounded-md bg-slate-100 px-2 py-1 text-xs font-bold text-slate-600">Weight {task.performanceWeight}</span>{task.isDelayed && <StatusBadge status="delayed" />}{task.isRequired && <span className="rounded-md bg-slate-100 px-2 py-1 text-xs font-bold text-slate-600">Required</span>}</div>
                  </td>
                  <td className="px-4 py-4 text-slate-700">
                    <p className="font-bold">{task.departmentName}</p>
                    {task.assignedToName && <p className="mt-1 text-xs text-slate-500">{task.assignedToName}</p>}
                  </td>
                  <td className="px-4 py-4 text-slate-600">{task.dueAt ? formatDisplayDate(task.dueAt) : 'Not set'}</td>
                  <td className="px-4 py-4"><StatusBadge status={task.status} /></td>
                  <td className="px-4 py-4">
                    {task.eventTaskId && task.canUpdate
                      ? <Link href={`/staff/tasks/${task.eventTaskId}`} className="font-extrabold text-uiussc-orange hover:text-[#e85d00]">Open task</Link>
                      : <span className="text-xs font-bold text-slate-400">{checklist.checklistStatus === 'draft' ? 'Not published' : task.responsibilityStatus === 'accepted' ? 'View only' : 'Awaiting department acceptance'}</span>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  )
}
