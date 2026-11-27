import AdminActionForm from '@/components/admin/AdminActionForm'
import StatusBadge from '@/components/admin/StatusBadge'
import { changeEventVolunteerStatusAction } from '@/features/event-volunteers/actions'
import type { EventDuty } from '@/features/event-volunteers/types'
import { formatDisplayDateTime, formatEventDate } from '@/lib/date'

type MyEventDutiesProps = {
  duties: EventDuty[]
  available: boolean
  allowConfirmation?: boolean
  compact?: boolean
}

export default function MyEventDuties({ duties, available, allowConfirmation = true, compact = false }: MyEventDutiesProps){
  return (
    <section aria-labelledby="my-event-duties-heading">
      <div>
        <p className="text-xs font-bold uppercase text-uiussc-green">Operational assignments</p>
        <h2 id="my-event-duties-heading" className="mt-1 text-2xl font-extrabold text-uiussc-navy">My Event Duties</h2>
      </div>

      {!available ? (
        <p className="mt-4 rounded-md border border-amber-200 bg-amber-50 p-4 text-sm font-semibold text-amber-900" role="status">Event duties are temporarily unavailable.</p>
      ) : duties.length === 0 ? (
        <p className="mt-4 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">You do not have an active event duty.</p>
      ) : (
        <div className={`mt-4 grid gap-4 ${compact ? '' : 'lg:grid-cols-2'}`}>
          {duties.map((duty) => (
            <article key={duty.assignmentId} className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div>
                  <p className="text-xs font-bold uppercase text-uiussc-green">{duty.departmentName}</p>
                  <h3 className="mt-2 text-lg font-extrabold text-uiussc-navy">{duty.eventName}</h3>
                </div>
                <StatusBadge status={duty.status} />
              </div>
              <dl className="mt-4 grid gap-2 text-sm text-slate-600">
                <div><dt className="inline font-bold text-uiussc-charcoal">Duty: </dt><dd className="inline">{duty.dutyTitle}</dd></div>
                <div><dt className="inline font-bold text-uiussc-charcoal">Type: </dt><dd className="inline">{formatLabel(duty.assignmentType)}</dd></div>
                <div><dt className="inline font-bold text-uiussc-charcoal">Event date: </dt><dd className="inline">{formatEventDate(duty.eventDate)}</dd></div>
                <div><dt className="inline font-bold text-uiussc-charcoal">Time: </dt><dd className="inline">{formatDutyTime(duty.startTime, duty.endTime)}</dd></div>
                <div><dt className="inline font-bold text-uiussc-charcoal">Location: </dt><dd className="inline">{duty.location ?? 'To be confirmed'}</dd></div>
              </dl>
              {allowConfirmation && duty.status === 'assigned' && (
                <div className="mt-4 max-w-44">
                  <AdminActionForm
                    action={changeEventVolunteerStatusAction}
                    id={duty.assignmentId}
                    submitLabel="Confirm duty"
                    fields={<input type="hidden" name="status" value="confirmed" />}
                  />
                </div>
              )}
            </article>
          ))}
        </div>
      )}
    </section>
  )
}

function formatDutyTime(start: string | null, end: string | null){
  if(!start || !end) return 'To be confirmed'
  return `${formatDisplayDateTime(start)} to ${formatDisplayDateTime(end)}`
}

function formatLabel(value: string){
  return value.replaceAll('_', ' ').replace(/\b\w/g, (letter) => letter.toUpperCase())
}

