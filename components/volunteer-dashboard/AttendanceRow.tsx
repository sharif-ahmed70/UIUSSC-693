'use client'

import { useState } from 'react'
import SafeImage from '@/components/media/SafeImage'
import BoothAttendanceRow from './BoothAttendanceRow'
import type { VolunteerAttendanceMember } from '@/features/volunteer-dashboard/types'

export type AttendanceDraft = {
  memberId: string
  status: 'unmarked' | 'present' | 'absent'
  remarks: string
  correctionReason: string
  slotStart: string
  slotEnd: string
}

export default function AttendanceRow({
  member,
  draft,
  canManage,
  canCorrect,
  attendanceType,
  highlight,
  onChange,
}: {
  member: VolunteerAttendanceMember
  draft: AttendanceDraft
  canManage: boolean
  canCorrect: boolean
  attendanceType: 'meeting' | 'booth'
  highlight: boolean
  onChange: (draft: AttendanceDraft) => void
}){
  const [expanded, setExpanded] = useState(false)
  const isMarked = member.attendanceStatus === 'present' || member.attendanceStatus === 'absent'
  const canEdit = isMarked ? canCorrect : canManage
  const isCorrection = isMarked && (
    draft.status !== member.attendanceStatus || draft.remarks !== (member.remarks ?? '')
  )

  return (
    <>
      <tr id={`member-${member.volunteerProfileId}`} className={`border-b border-slate-100 align-top ${highlight ? 'bg-amber-50' : ''}`}>
        <td className="px-3 py-3 text-sm font-bold text-slate-600">{member.serialNumber || '—'}</td>
        <td className="px-3 py-3">
          <SafeImage src={member.pictureUrl} alt="" className="h-10 w-10 rounded-full" />
        </td>
        <td className="px-3 py-3">
          <p className="text-sm font-extrabold text-uiussc-charcoal">{member.fullName}</p>
          {attendanceType === 'booth' && <button type="button" onClick={() => setExpanded((value) => !value)} className="mt-1 text-xs font-bold text-uiussc-orange">
            {expanded ? 'Hide booth rows' : 'Booth rows'}
          </button>}
        </td>
        <td className="px-3 py-3 text-sm text-slate-600">
          <p>{member.studentId ?? 'Not set'}</p>
          {member.academicDepartment && <p className="mt-1 text-xs text-slate-500">{member.academicDepartment}</p>}
        </td>
        {attendanceType === 'booth' && (
          <td className="px-3 py-3">
            <p className="w-64 text-sm font-extrabold text-uiussc-charcoal">{member.dutyTitle ?? 'Booth duty'}</p>
            <p className="mt-1 w-64 text-xs font-semibold text-slate-600">{formatBoothSlot(member.boothStartAt, member.boothEndAt)}</p>
            {member.dutyLocation && <p className="mt-1 text-xs text-slate-500">{member.dutyLocation}</p>}
          </td>
        )}
        <td className="px-3 py-3">
          <input
            type="checkbox"
            checked={draft.status === 'present'}
            disabled={!canEdit}
            onChange={(event) => onChange({ ...draft, status: event.currentTarget.checked ? 'present' : 'unmarked' })}
            aria-label={`Mark ${member.fullName} present`}
            className="h-5 w-5 rounded border-slate-300 text-uiussc-green focus:ring-uiussc-green"
          />
        </td>
        <td className="px-3 py-3">
          <input
            type="checkbox"
            checked={draft.status === 'absent'}
            disabled={!canEdit}
            onChange={(event) => onChange({ ...draft, status: event.currentTarget.checked ? 'absent' : 'unmarked' })}
            aria-label={`Mark ${member.fullName} absent`}
            className="h-5 w-5 rounded border-slate-300 text-uiussc-orange focus:ring-uiussc-orange"
          />
        </td>
        <td className="px-3 py-3">
          <input
            value={draft.remarks}
            disabled={!canEdit}
            onChange={(event) => onChange({ ...draft, remarks: event.currentTarget.value })}
            placeholder="Remarks"
            className="min-h-10 w-52 rounded-md border border-slate-200 px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20 disabled:bg-slate-50"
            aria-label={`Remarks for ${member.fullName}`}
          />
          {isCorrection && (
            <div className="mt-2 w-52 rounded-md border border-amber-200 bg-amber-50 p-2">
              <p className="text-xs font-bold text-amber-900">Previous: {statusLabel(member.attendanceStatus)}</p>
              <p className="mt-1 text-xs font-bold text-amber-900">New: {statusLabel(draft.status)}</p>
              <input
                value={draft.correctionReason}
                required
                onChange={(event) => onChange({ ...draft, correctionReason: event.currentTarget.value })}
                placeholder="Reason for correction"
                className="mt-2 min-h-10 w-full rounded-md border border-amber-300 px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-amber-300/30"
                aria-label={`Correction reason for ${member.fullName}`}
              />
            </div>
          )}
        </td>
        <td className="px-3 py-3 text-xs font-semibold text-slate-500">{member.updatedAt ? new Date(member.updatedAt).toLocaleString() : 'Not updated'}</td>
      </tr>
      {attendanceType === 'booth' && expanded && (
        <tr className="border-b border-slate-100 bg-slate-50">
          <td colSpan={attendanceType === 'booth' ? 9 : 8} className="px-3 py-3">
            <BoothAttendanceRow records={member.boothRecords} />
          </td>
        </tr>
      )}
    </>
  )
}

function statusLabel(status: AttendanceDraft['status']){
  return status.charAt(0).toUpperCase() + status.slice(1)
}

function formatBoothSlot(start: string | null, end: string | null){
  if(!start || !end) return 'Assignment time not set'
  const formatter = new Intl.DateTimeFormat('en-GB', {
    day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit', timeZone: 'Asia/Dhaka',
  })
  return `${formatter.format(new Date(start))} to ${formatter.format(new Date(end))}`
}
