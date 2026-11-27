import Link from 'next/link'
import type { MemberAttendanceHistory, MemberParticipationHistory } from '@/features/account-dashboard/types'
import { formatDisplayDate } from '@/lib/date'

export default function MemberActivityHistory({ participation, attendance, available }: { participation: MemberParticipationHistory[]; attendance: MemberAttendanceHistory[]; available: boolean }){
  if(!available){
    return <p className="rounded-md border border-amber-200 bg-amber-50 p-4 text-sm font-semibold text-amber-900" role="status">Your activity history is temporarily unavailable.</p>
  }

  return (
    <section aria-labelledby="participation-history-heading">
      <div>
        <p className="text-xs font-bold uppercase text-uiussc-green">My records</p>
        <h2 id="participation-history-heading" className="mt-1 text-2xl font-extrabold text-uiussc-navy">Participation and attendance</h2>
      </div>
      <div className="mt-4 grid gap-5 lg:grid-cols-2">
        <div>
          <h3 className="text-lg font-extrabold text-uiussc-navy">Event participation</h3>
          {participation.length > 0 ? (
            <div className="mt-3 grid gap-3">
              {participation.map((entry) => (
                <article key={entry.registrationId} className="rounded-lg border border-slate-200 bg-white p-4 shadow-sm">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div>
                      <Link href={`/events/${entry.eventSlug}`} className="font-extrabold text-uiussc-navy transition hover:text-uiussc-green">{entry.eventTitle}</Link>
                      <p className="mt-1 text-sm text-slate-500">{formatDisplayDate(entry.eventDate)} · {entry.participationRole}</p>
                    </div>
                    <StatusBadge status={entry.attendanceStatus} />
                  </div>
                </article>
              ))}
            </div>
          ) : <Empty message="No event participation is linked to your account yet." />}
        </div>

        <div>
          <h3 className="text-lg font-extrabold text-uiussc-navy">Recent attendance</h3>
          {attendance.length > 0 ? (
            <div className="mt-3 grid gap-3">
              {attendance.map((entry) => (
                <article key={entry.recordId} className="rounded-lg border border-slate-200 bg-white p-4 shadow-sm">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div>
                      <p className="font-extrabold text-uiussc-navy">{entry.activityName}</p>
                      <p className="mt-1 text-sm text-slate-500">{formatDisplayDate(entry.activityDate)} · {formatLabel(entry.attendanceType)}</p>
                    </div>
                    <StatusBadge status={entry.attendanceStatus} />
                  </div>
                  {entry.remarks && <p className="mt-3 text-sm leading-6 text-slate-600">{entry.remarks}</p>}
                </article>
              ))}
            </div>
          ) : <Empty message="No attendance has been recorded yet." />}
        </div>
      </div>
    </section>
  )
}

function StatusBadge({ status }: { status: string }){
  const className = status === 'present'
    ? 'bg-emerald-100 text-emerald-800'
    : status === 'absent'
      ? 'bg-red-100 text-red-800'
      : 'bg-slate-100 text-slate-600'
  return <span className={`rounded-full px-3 py-1 text-xs font-bold ${className}`}>{formatLabel(status)}</span>
}

function Empty({ message }: { message: string }){
  return <p className="mt-3 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">{message}</p>
}

function formatLabel(value: string){
  return value.replaceAll('_', ' ').replace(/\b\w/g, (letter) => letter.toUpperCase())
}
