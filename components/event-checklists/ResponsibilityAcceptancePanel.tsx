import AdminActionForm from '@/components/admin/AdminActionForm'
import ProgressBar from '@/components/admin/ProgressBar'
import StatusBadge from '@/components/admin/StatusBadge'
import { acceptChecklistResponsibilityAction, reopenChecklistResponsibilityAction, requestChecklistModificationAction } from '@/features/event-responsibilities/actions'
import type { DepartmentResponsibilitySummary } from '@/features/event-responsibilities/types'
import { formatDisplayDate } from '@/lib/date'

type Props = {
  eventId: string
  operationId?: string
  responsibilities: DepartmentResponsibilitySummary[]
}

export default function ResponsibilityAcceptancePanel({ eventId, operationId, responsibilities }: Props){
  if (responsibilities.length === 0) return null
  return (
    <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
      <h2 className="text-xl font-extrabold text-uiussc-charcoal">Department responsibility</h2>
      <p className="mt-1 text-sm text-slate-600">Published tasks remain inactive until the assigned department accepts responsibility.</p>
      <div className="mt-5 grid gap-4 lg:grid-cols-2">
        {responsibilities.map((responsibility) => (
          <article key={responsibility.assignmentId} className="rounded-md border border-slate-200 p-4">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div>
                <h3 className="font-extrabold text-uiussc-charcoal">{responsibility.departmentName}</h3>
                <div className="mt-2"><StatusBadge status={responsibility.status} /></div>
              </div>
              <p className="text-sm font-extrabold text-uiussc-orange">{responsibility.weightedCompletionPercent}% weighted</p>
            </div>
            <div className="mt-4"><ProgressBar value={responsibility.completionPercent} label={`${responsibility.approvedTasks}/${responsibility.totalTasks} approved`} /></div>
            <p className="mt-3 text-xs font-bold text-slate-500">
              Weight {responsibility.approvedWeight}/{responsibility.totalWeight} · {responsibility.delayedTasks} delayed · {responsibility.revisionRequiredTasks} revisions
            </p>
            {responsibility.acceptedAt && <p className="mt-2 text-xs text-slate-500">Accepted by {responsibility.acceptedByName ?? 'Department reviewer'} · {formatDisplayDate(responsibility.acceptedAt)}</p>}
            {responsibility.modificationReason && <p className="mt-3 rounded-md bg-amber-50 p-3 text-sm text-amber-900">Requested change: {responsibility.modificationReason}</p>}

            {responsibility.canAccept && responsibility.status === 'pending' && (
              <div className="mt-4 grid gap-3 sm:grid-cols-2">
                <AdminActionForm
                  action={acceptChecklistResponsibilityAction}
                  id={responsibility.assignmentId}
                  submitLabel="Accept Responsibility"
                  fields={<>
                    <input type="hidden" name="eventId" value={eventId} />
                    {operationId && <input type="hidden" name="operationId" value={operationId} />}
                  </>}
                />
                <AdminActionForm
                  action={requestChecklistModificationAction}
                  id={responsibility.assignmentId}
                  submitLabel="Request Modification"
                  fields={<>
                    <input type="hidden" name="eventId" value={eventId} />
                    {operationId && <input type="hidden" name="operationId" value={operationId} />}
                    <textarea name="reason" required placeholder="Explain what must change before acceptance" className="min-h-20 rounded-md border border-slate-200 p-3 text-sm" />
                  </>}
                />
              </div>
            )}

            {responsibility.canManage && responsibility.status === 'modification_requested' && (
              <div className="mt-4">
                <AdminActionForm
                  action={reopenChecklistResponsibilityAction}
                  id={responsibility.assignmentId}
                  submitLabel="Mark Updated & Request Acceptance"
                  fields={<>
                    <input type="hidden" name="eventId" value={eventId} />
                    {operationId && <input type="hidden" name="operationId" value={operationId} />}
                    <textarea name="note" placeholder="Summarize the responsibility changes" className="min-h-20 rounded-md border border-slate-200 p-3 text-sm" />
                  </>}
                />
              </div>
            )}
          </article>
        ))}
      </div>
    </section>
  )
}
