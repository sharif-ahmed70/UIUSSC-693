import AdminActionForm from '@/components/admin/AdminActionForm'
import StatusBadge from '@/components/admin/StatusBadge'
import { eventDutyTypes } from '@/data/event-duties'
import { assignEventVolunteerAction, changeEventVolunteerStatusAction } from '@/features/event-volunteers/actions'
import type { EventDutyManagementData } from '@/features/event-volunteers/types'
import { formatDisplayDateTime, formatEventDate } from '@/lib/date'

export default function EventDutyManagement({ data }: { data: EventDutyManagementData }){
  const scope = data.selectedScope

  return (
    <div className="space-y-6">
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <h2 className="text-xl font-extrabold text-uiussc-charcoal">Assignment scope</h2>
        <p className="mt-2 text-sm text-slate-600">Only event and department combinations covered by your effective permissions are available.</p>
        {data.scopes.length > 0 ? (
          <form method="get" className="mt-4 flex flex-col gap-3 sm:flex-row sm:items-end">
            <label className="grid flex-1 gap-1.5 text-sm font-bold text-slate-700">
              Event and department
              <select name="scope" defaultValue={scope ? `${scope.eventId}:${scope.departmentId}` : ''} className="min-h-11 rounded-md border border-slate-300 bg-white px-3 py-2 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">
                {data.scopes.map((item) => (
                  <option key={`${item.eventId}:${item.departmentId}`} value={`${item.eventId}:${item.departmentId}`}>
                    {item.eventName} - {item.departmentName}
                  </option>
                ))}
              </select>
            </label>
            <button type="submit" className="min-h-11 rounded-md bg-uiussc-charcoal px-5 py-2 text-sm font-extrabold text-white transition hover:bg-slate-800 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Load scope</button>
          </form>
        ) : (
          <p className="mt-4 rounded-md bg-slate-50 p-4 text-sm font-semibold text-slate-600">No manageable event department is available for your current access.</p>
        )}
      </section>

      {scope && (
        <>
          <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
            <p className="text-xs font-bold uppercase tracking-[0.16em] text-uiussc-orange">{scope.departmentName}</p>
            <h2 className="mt-2 text-xl font-extrabold text-uiussc-charcoal">Assign a volunteer</h2>
            <p className="mt-2 text-sm text-slate-600">{scope.eventName} - {formatEventDate(scope.eventDate)}</p>
            <div className="mt-5 max-w-2xl">
              <AdminActionForm
                action={assignEventVolunteerAction}
                submitLabel="Save assignment"
                fields={
                  <>
                    <input type="hidden" name="eventId" value={scope.eventId} />
                    <input type="hidden" name="departmentId" value={scope.departmentId} />
                    <label className="grid gap-1.5 text-sm font-bold text-slate-700">Volunteer
                      <select required name="volunteerProfileId" defaultValue="" className={inputClass}>
                        <option value="" disabled>Select volunteer</option>
                        {data.candidates.map((candidate) => (
                          <option key={candidate.profileId} value={candidate.profileId}>{candidate.fullName}{candidate.studentId ? ` (${candidate.studentId})` : ''}</option>
                        ))}
                      </select>
                    </label>
                    <div className="grid gap-3 sm:grid-cols-2">
                      <label className="grid gap-1.5 text-sm font-bold text-slate-700">Duty title
                        <input required name="dutyTitle" maxLength={160} className={inputClass} placeholder="Booth coordinator" />
                      </label>
                      <label className="grid gap-1.5 text-sm font-bold text-slate-700">Assignment type
                        <select name="assignmentType" defaultValue="general" className={inputClass}>
                          {eventDutyTypes.map((type) => <option key={type.value} value={type.value}>{type.label}</option>)}
                        </select>
                      </label>
                    </div>
                    <label className="grid gap-1.5 text-sm font-bold text-slate-700">Location
                      <input name="location" maxLength={200} className={inputClass} placeholder="UIU campus lobby" />
                    </label>
                    <div className="grid gap-3 sm:grid-cols-2">
                      <label className="grid gap-1.5 text-sm font-bold text-slate-700">Duty starts
                        <input type="datetime-local" name="startTime" className={inputClass} />
                      </label>
                      <label className="grid gap-1.5 text-sm font-bold text-slate-700">Duty ends
                        <input type="datetime-local" name="endTime" className={inputClass} />
                      </label>
                    </div>
                  </>
                }
              />
            </div>
          </section>

          <section aria-labelledby="managed-duties-heading">
            <div className="flex flex-wrap items-end justify-between gap-3">
              <div>
                <p className="text-xs font-bold uppercase tracking-[0.16em] text-uiussc-orange">Current roster</p>
                <h2 id="managed-duties-heading" className="mt-2 text-xl font-extrabold text-uiussc-charcoal">Volunteer duties</h2>
              </div>
              <p className="text-sm font-semibold text-slate-500">{data.assignments.length} assignment{data.assignments.length === 1 ? '' : 's'}</p>
            </div>
            {data.assignments.length === 0 ? (
              <p className="mt-4 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">No volunteer duties have been assigned in this scope.</p>
            ) : (
              <div className="mt-4 grid gap-4">
                {data.assignments.map((assignment) => (
                  <article key={assignment.assignmentId} className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div>
                        <h3 className="text-lg font-extrabold text-uiussc-charcoal">{assignment.volunteerName}</h3>
                        <p className="mt-1 text-sm text-slate-500">{assignment.studentId ?? 'No student ID'} - {assignment.dutyTitle}</p>
                      </div>
                      <StatusBadge status={assignment.status} />
                    </div>
                    <p className="mt-3 text-sm text-slate-600">{formatLabel(assignment.assignmentType)} - {assignment.location ?? 'Location to be confirmed'}</p>
                    <p className="mt-1 text-sm text-slate-600">{assignment.startTime && assignment.endTime ? `${formatDisplayDateTime(assignment.startTime)} to ${formatDisplayDateTime(assignment.endTime)}` : 'Duty time to be confirmed'}</p>
                    {!['completed', 'cancelled'].includes(assignment.status) && (
                      <div className="mt-4 grid gap-4 border-t border-slate-100 pt-4 sm:grid-cols-2">
                        <AdminActionForm action={changeEventVolunteerStatusAction} id={assignment.assignmentId} submitLabel="Mark completed" fields={<input type="hidden" name="status" value="completed" />} />
                        <AdminActionForm
                          action={changeEventVolunteerStatusAction}
                          id={assignment.assignmentId}
                          submitLabel="Cancel duty"
                          danger
                          fields={<><input type="hidden" name="status" value="cancelled" /><textarea required name="reason" maxLength={500} className={inputClass} placeholder="Cancellation reason" /></>}
                        />
                      </div>
                    )}
                  </article>
                ))}
              </div>
            )}
          </section>
        </>
      )}

      {!data.available && <p className="rounded-md border border-amber-200 bg-amber-50 p-4 text-sm font-semibold text-amber-900" role="status">Some assignment data is temporarily unavailable.</p>}
    </div>
  )
}

const inputClass = 'min-h-11 w-full rounded-md border border-slate-300 bg-white px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'

function formatLabel(value: string){
  return value.replaceAll('_', ' ').replace(/\b\w/g, (letter) => letter.toUpperCase())
}

