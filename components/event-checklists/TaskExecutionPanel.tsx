import AdminActionForm from '@/components/admin/AdminActionForm'
import EvidenceLinkFields from '@/components/staff/EvidenceLinkFields'
import { changeTaskStatusAction } from '@/features/event-tasks/actions'
import { addTaskUpdateAction, beginTaskReviewAction } from '@/features/event-execution/actions'
import type { TaskUpdate } from '@/features/event-execution/types'
import { formatDisplayDate } from '@/lib/date'

type Props = {
  taskId: string
  status: string
  progressPercent: number
  canUpdate: boolean
  canReview: boolean
  reviewSubmissionId: string | null
  reviewSubmissionStatus: string | null
  updates: TaskUpdate[]
}

export default function TaskExecutionPanel({ taskId, status, progressPercent, canUpdate, canReview, reviewSubmissionId, reviewSubmissionStatus, updates }: Props){
  return (
    <section className="grid gap-5 lg:grid-cols-2">
      <div className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <h2 className="text-xl font-extrabold text-uiussc-charcoal">Execute task</h2>
        <p className="mt-1 text-sm text-slate-600">Start the task, record practical updates, then submit the completed work for review.</p>

        {canUpdate && status === 'assigned' && (
          <div className="mt-4 max-w-xs">
            <AdminActionForm
              action={changeTaskStatusAction}
              id={taskId}
              submitLabel="Start Task"
              fields={<><input type="hidden" name="status" value="in_progress" /><input type="hidden" name="reason" value="Task execution started" /></>}
            />
          </div>
        )}

        {canUpdate && !['completed', 'cancelled'].includes(status) && (
          <div className="mt-5">
            <AdminActionForm
              action={addTaskUpdateAction}
              id={taskId}
              submitLabel="Submit Update"
              fields={
                <div className="grid gap-4">
                  <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Update note
                    <textarea name="updateNote" required placeholder="What was completed, what changed, and what happens next?" className="min-h-28 rounded-md border border-slate-200 p-3 font-normal" />
                  </label>
                  <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Progress
                    <input name="progressPercent" type="number" min="0" max="100" defaultValue={progressPercent} className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal" />
                  </label>
                  <EvidenceLinkFields />
                </div>
              }
            />
          </div>
        )}

        {canReview && reviewSubmissionId && reviewSubmissionStatus === 'submitted' && (
          <div className="mt-5 max-w-xs">
            <AdminActionForm action={beginTaskReviewAction} id={reviewSubmissionId} submitLabel="Begin Review" />
          </div>
        )}
      </div>

      <div className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <h2 className="text-xl font-extrabold text-uiussc-charcoal">Task updates</h2>
        <div className="mt-4 grid gap-3">
          {updates.length === 0 ? <p className="text-sm font-bold text-slate-500">No progress updates yet.</p> : updates.map((update) => (
            <article key={update.id} className="rounded-md border border-slate-200 p-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <p className="font-extrabold text-uiussc-charcoal">{update.creatorName}</p>
                <p className="text-xs font-bold text-slate-500">{formatDisplayDate(update.createdAt)}</p>
              </div>
              <p className="mt-2 text-sm leading-6 text-slate-700">{update.updateNote}</p>
              {update.progressPercent !== null && <p className="mt-2 text-xs font-extrabold text-uiussc-orange">{update.progressPercent}% progress</p>}
              {update.evidenceLinks.length > 0 && (
                <div className="mt-3 flex flex-wrap gap-2">
                  {update.evidenceLinks.map((evidence) => (
                    <a key={evidence.id} href={evidence.url} target="_blank" rel="noreferrer noopener" className="rounded-md border border-slate-200 px-3 py-2 text-xs font-bold text-uiussc-orange">
                      {evidence.label}
                    </a>
                  ))}
                </div>
              )}
            </article>
          ))}
        </div>
      </div>
    </section>
  )
}
