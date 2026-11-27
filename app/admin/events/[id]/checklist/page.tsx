import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminActionForm from '@/components/admin/AdminActionForm'
import AdminHeader from '@/components/admin/AdminHeader'
import ChecklistProgressDashboard from '@/components/event-checklists/ChecklistProgressDashboard'
import EventChecklistOverview from '@/components/event-checklists/EventChecklistOverview'
import ResponsibilityAcceptancePanel from '@/components/event-checklists/ResponsibilityAcceptancePanel'
import { addEventChecklistTaskAction, loadEventChecklistAction, publishEventChecklistAction, removeEventChecklistTaskAction, updateEventChecklistTaskAction } from '@/features/event-checklists/actions'
import { getChecklistTemplates } from '@/features/checklist-templates/queries'
import { getEventChecklist } from '@/features/event-checklists/queries'
import { getChecklistProgress } from '@/features/event-execution/queries'
import { setChecklistTaskWeightAction } from '@/features/event-responsibilities/actions'
import { getEventResponsibilities } from '@/features/event-responsibilities/queries'
import { getActiveDepartmentsForEventAssignments, getAdminEventOperation } from '@/features/event-operations/queries'
import type { EventChecklistTask } from '@/features/event-checklists/types'
import { formatEventDate } from '@/lib/date'

export default async function AdminEventChecklistPage({ params }: { params: Promise<{ id: string }> }){
  const { id } = await params
  const [event, departments, templates] = await Promise.all([
    getAdminEventOperation(id),
    getActiveDepartmentsForEventAssignments(),
    getChecklistTemplates(),
  ])
  if (!event) notFound()

  const [checklist, progress, responsibilities] = await Promise.all([getEventChecklist(event.eventId), getChecklistProgress(event.eventId), getEventResponsibilities(event.eventId)])

  return (
    <div className="space-y-6">
      <Link href={`/admin/events/${id}`} className="inline-flex text-sm font-bold text-uiussc-orange hover:text-[#e85d00]">Back to event operation</Link>
      <AdminHeader title={`${event.title} checklist`} description={`${formatEventDate(event.eventDate)} · reusable department workflow`} />

      {!checklist && (
        <section className="rounded-md border border-uiussc-orange/30 bg-white p-6 shadow-lg shadow-slate-900/5">
          <h2 className="text-xl font-extrabold text-uiussc-charcoal">Select checklist template</h2>
          <p className="mt-2 text-sm leading-6 text-slate-600">This creates an editable event-specific checklist. No department task is published until you approve the draft.</p>
          <div className="mt-4 max-w-sm">
            <AdminActionForm
              action={loadEventChecklistAction}
              submitLabel="Load Checklist Template"
              fields={<>
                <input type="hidden" name="eventId" value={event.eventId} />
                <input type="hidden" name="operationId" value={event.id} />
                <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Checklist template
                  <select name="eventType" required className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal">
                    {templates.filter((template) => template.status === 'active').map((template) => <option key={template.id} value={template.eventType}>{template.title} ({template.taskCount} tasks)</option>)}
                  </select>
                </label>
              </>}
            />
          </div>
        </section>
      )}

      {checklist && (
        <>
          <EventChecklistOverview checklist={checklist} />
          <ResponsibilityAcceptancePanel eventId={event.eventId} operationId={event.id} responsibilities={responsibilities} />
          {progress && <ChecklistProgressDashboard progress={progress} />}

          {checklist.canManage && checklist.checklistStatus === 'draft' && (
            <>
              <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
                <h2 className="text-xl font-extrabold text-uiussc-charcoal">Edit draft tasks</h2>
                <div className="mt-4 grid gap-4">
                  {checklist.tasks.map((task) => (
                    <ChecklistTaskEditor key={task.id} task={task} eventId={event.eventId} operationId={event.id} departments={departments} />
                  ))}
                </div>
              </section>

              <section className="grid gap-5 lg:grid-cols-2">
                <div className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
                  <h2 className="text-xl font-extrabold text-uiussc-charcoal">Add checklist task</h2>
                  <div className="mt-4">
                    <AdminActionForm
                      action={addEventChecklistTaskAction}
                      submitLabel="Add task"
                      fields={<ChecklistTaskFields eventId={event.eventId} operationId={event.id} departments={departments} />}
                    />
                  </div>
                </div>

                <div className="rounded-md border border-uiussc-green/30 bg-emerald-50 p-5">
                  <h2 className="text-xl font-extrabold text-uiussc-charcoal">Publish checklist</h2>
                  <p className="mt-2 text-sm leading-6 text-slate-600">Publishing creates department responsibilities and task records. Members cannot start execution until their Department Head accepts responsibility.</p>
                  <div className="mt-4">
                    <AdminActionForm
                      action={publishEventChecklistAction}
                      submitLabel="Publish Checklist"
                      fields={<>
                        <input type="hidden" name="eventId" value={event.eventId} />
                        <input type="hidden" name="operationId" value={event.id} />
                      </>}
                    />
                  </div>
                </div>
              </section>
            </>
          )}
        </>
      )}
    </div>
  )
}

function ChecklistTaskEditor({ task, eventId, operationId, departments }: { task: EventChecklistTask; eventId: string; operationId: string; departments: Awaited<ReturnType<typeof getActiveDepartmentsForEventAssignments>> }){
  return (
    <article className="rounded-md border border-slate-200 p-4">
      <p className="mb-3 text-xs font-extrabold uppercase tracking-wide text-slate-500">Task {task.serialNumber}</p>
      <AdminActionForm
        action={updateEventChecklistTaskAction}
        id={task.id}
        submitLabel="Save task"
        fields={<ChecklistTaskFields eventId={eventId} operationId={operationId} departments={departments} task={task} />}
      />      <div className="mt-3 rounded-md bg-slate-50 p-3">
        <AdminActionForm
          action={setChecklistTaskWeightAction}
          id={task.id}
          submitLabel="Save importance & weight"
          fields={
            <div className="grid gap-3 sm:grid-cols-2">
              <input type="hidden" name="eventId" value={eventId} />
              <input type="hidden" name="operationId" value={operationId} />
              <select name="importanceLevel" defaultValue={task.importanceLevel} className="min-h-10 rounded-md border border-slate-200 px-3 text-sm">
                <option value="low">Low</option><option value="medium">Medium</option><option value="high">High</option><option value="critical">Critical</option>
              </select>
              <input name="performanceWeight" type="number" min="1" max="10" defaultValue={task.performanceWeight} className="min-h-10 rounded-md border border-slate-200 px-3 text-sm" aria-label="Performance weight" />
            </div>
          }
        />
      </div>
      <div className="mt-3 max-w-xs">
        <AdminActionForm
          action={removeEventChecklistTaskAction}
          id={task.id}
          submitLabel="Remove task"
          danger
          fields={<>
            <input type="hidden" name="eventId" value={eventId} />
            <input type="hidden" name="operationId" value={operationId} />
          </>}
        />
      </div>
    </article>
  )
}

function ChecklistTaskFields({ eventId, operationId, departments, task }: { eventId: string; operationId: string; departments: Awaited<ReturnType<typeof getActiveDepartmentsForEventAssignments>>; task?: EventChecklistTask }){
  return (
    <div className="grid gap-3">
      <input type="hidden" name="eventId" value={eventId} />
      <input type="hidden" name="operationId" value={operationId} />
      <input type="hidden" name="assignedToProfileId" value={task?.assignedToProfileId ?? ''} />
      <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Task title
        <input name="taskTitle" required defaultValue={task?.taskTitle} className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal" />
      </label>
      <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Description
        <textarea name="taskDescription" defaultValue={task?.taskDescription} className="min-h-20 rounded-md border border-slate-200 p-3 font-normal" />
      </label>
      <div className="grid gap-3 md:grid-cols-2">
        <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Department
          <select name="departmentId" required defaultValue={task?.departmentId ?? ''} className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal">
            <option value="">Select department</option>
            {departments.map((department) => <option key={department.id} value={department.id}>{department.name}</option>)}
          </select>
        </label>
        <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Priority
          <select name="priority" defaultValue={task?.priority ?? 'normal'} className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal">
            <option value="low">Low</option><option value="normal">Medium</option><option value="high">High</option><option value="urgent">Critical</option>
          </select>
        </label>
        <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Deadline
          <input name="dueAt" type="datetime-local" defaultValue={toLocalInput(task?.dueAt)} className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal" />
        </label>
        <label className="grid gap-2 text-sm font-bold text-uiussc-charcoal">Required
          <select name="isRequired" defaultValue={task?.isRequired === false ? 'no' : 'yes'} className="min-h-10 rounded-md border border-slate-200 px-3 py-2 font-normal">
            <option value="yes">Yes</option><option value="no">No</option>
          </select>
        </label>
      </div>
    </div>
  )
}

function toLocalInput(value?: string | null){
  if (!value) return ''
  const date = new Date(value)
  const offset = date.getTimezoneOffset() * 60_000
  return new Date(date.getTime() - offset).toISOString().slice(0, 16)
}
