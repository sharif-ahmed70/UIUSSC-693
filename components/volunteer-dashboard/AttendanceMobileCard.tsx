'use client'

import SafeImage from '@/components/media/SafeImage'
import type { VolunteerAttendanceMember } from '@/features/volunteer-dashboard/types'
import type { AttendanceDraft } from './AttendanceRow'

export default function AttendanceMobileCard({
  member, draft, canManage, canCorrect, attendanceType, onChange,
}: {
  member: VolunteerAttendanceMember
  draft: AttendanceDraft
  canManage: boolean
  canCorrect: boolean
  attendanceType: 'meeting' | 'booth'
  onChange: (draft: AttendanceDraft) => void
}){
  const isMarked = member.attendanceStatus !== 'unmarked'
  const canEdit = isMarked ? canCorrect : canManage
  const isCorrection = isMarked && (
    draft.status !== member.attendanceStatus || draft.remarks !== (member.remarks ?? '')
  )

  return (
    <article className="rounded-md border border-slate-200 bg-white p-4">
      <div className="flex items-start gap-3">
        <SafeImage src={member.pictureUrl} alt="" className="h-12 w-12 shrink-0 rounded-full" />
        <div className="min-w-0 flex-1">
          <div className="flex items-start justify-between gap-2">
            <div>
              <h3 className="font-extrabold text-uiussc-charcoal">{member.fullName}</h3>
              <p className="mt-1 text-xs font-semibold text-slate-500">Serial {member.serialNumber || '-'} / {member.studentId ?? 'Student ID not set'}</p>
            </div>
            <span className="rounded-full bg-slate-100 px-2 py-1 text-xs font-bold text-slate-600">{member.memberType}</span>
          </div>
          {member.academicDepartment && <p className="mt-1 text-xs text-slate-500">{member.academicDepartment}</p>}
        </div>
      </div>

      {attendanceType === 'booth' && (
        <div className="mt-3 rounded-md bg-slate-50 p-3 text-sm">
          <p className="font-extrabold text-uiussc-charcoal">{member.dutyTitle ?? 'Booth duty'}</p>
          <p className="mt-1 text-xs font-semibold text-slate-600">{formatSlot(member.boothStartAt, member.boothEndAt)}</p>
          {member.dutyLocation && <p className="mt-1 text-xs text-slate-500">{member.dutyLocation}</p>}
        </div>
      )}

      <fieldset className="mt-4" disabled={!canEdit}>
        <legend className="text-xs font-extrabold uppercase tracking-[0.12em] text-slate-500">Attendance</legend>
        <div className="mt-2 grid grid-cols-2 gap-2">
          <label className={`flex min-h-11 items-center gap-2 rounded-md border px-3 text-sm font-bold ${draft.status === 'present' ? 'border-emerald-500 bg-emerald-50 text-emerald-800' : 'border-slate-200 text-slate-700'}`}>
            <input type="checkbox" checked={draft.status === 'present'} onChange={(event) => onChange({ ...draft, status: event.currentTarget.checked ? 'present' : 'unmarked' })} className="h-5 w-5" />
            Present
          </label>
          <label className={`flex min-h-11 items-center gap-2 rounded-md border px-3 text-sm font-bold ${draft.status === 'absent' ? 'border-red-400 bg-red-50 text-red-800' : 'border-slate-200 text-slate-700'}`}>
            <input type="checkbox" checked={draft.status === 'absent'} onChange={(event) => onChange({ ...draft, status: event.currentTarget.checked ? 'absent' : 'unmarked' })} className="h-5 w-5" />
            Absent
          </label>
        </div>
      </fieldset>

      <label className="mt-3 grid gap-1 text-xs font-bold text-slate-600">
        Remarks
        <input value={draft.remarks} disabled={!canEdit} onChange={(event) => onChange({ ...draft, remarks: event.currentTarget.value })} className={controlClass} placeholder="Optional remarks" />
      </label>

      {isCorrection && (
        <div className="mt-3 rounded-md border border-amber-200 bg-amber-50 p-3">
          <p className="text-xs font-bold text-amber-900">Previous: {label(member.attendanceStatus)} / New: {label(draft.status)}</p>
          <label className="mt-2 grid gap-1 text-xs font-bold text-amber-900">
            Correction reason
            <input required value={draft.correctionReason} onChange={(event) => onChange({ ...draft, correctionReason: event.currentTarget.value })} className={controlClass} />
          </label>
        </div>
      )}

      <p className="mt-3 text-xs font-semibold text-slate-400">Last updated: {member.updatedAt ? new Date(member.updatedAt).toLocaleString() : 'Not updated'}</p>
    </article>
  )
}

function label(value: AttendanceDraft['status']){
  return value.charAt(0).toUpperCase() + value.slice(1)
}

function formatSlot(start: string | null, end: string | null){
  if(!start || !end) return 'Assignment time not set'
  const formatter = new Intl.DateTimeFormat('en-GB', { day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit', timeZone: 'Asia/Dhaka' })
  return `${formatter.format(new Date(start))} to ${formatter.format(new Date(end))}`
}

const controlClass = 'min-h-11 rounded-md border border-slate-200 bg-white px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20 disabled:bg-slate-50'
