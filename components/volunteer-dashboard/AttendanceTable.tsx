'use client'

import Link from 'next/link'
import { useActionState, useEffect, useState } from 'react'
import { departments } from '@/data/membership'
import { submitVolunteerAttendanceAction, type VolunteerDashboardActionState } from '@/features/volunteer-dashboard/actions'
import type { VolunteerAttendanceMember } from '@/features/volunteer-dashboard/types'
import AttendanceRow, { type AttendanceDraft } from './AttendanceRow'

const initialState: VolunteerDashboardActionState = { status: 'idle' }

type AttendanceTableProps = {
  attendanceEventId: string | null
  attendanceType: 'meeting' | 'booth'
  members: VolunteerAttendanceMember[]
  canManage: boolean
  canCorrect: boolean
  highlightMemberId?: string | null
  totalCount: number
  page: number
  pageSize: number
  search: string
  memberType: string
  department: string
}

export default function AttendanceTable(props: AttendanceTableProps){
  const {
    attendanceEventId, attendanceType, members, canManage, canCorrect,
    highlightMemberId, totalCount, page, pageSize, search, memberType, department,
  } = props
  const [state, formAction, isPending] = useActionState(submitVolunteerAttendanceAction, initialState)
  const [dirtyMemberIds, setDirtyMemberIds] = useState<Set<string>>(() => new Set())
  const [drafts, setDrafts] = useState<Record<string, AttendanceDraft>>(() => createDrafts(members))

  useEffect(() => {
    setDrafts(createDrafts(members))
    setDirtyMemberIds(new Set())
  }, [members])

  useEffect(() => {
    if(state.status === 'success') setDirtyMemberIds(new Set())
  }, [state.status])

  const maxPage = Math.max(Math.ceil(totalCount / pageSize), 1)
  const currentPage = Math.min(page, maxPage)
  const records = Array.from(dirtyMemberIds)
    .map((memberId) => drafts[memberId])
    .filter((record): record is AttendanceDraft => Boolean(record))

  return (
    <section className="rounded-md border border-slate-200 bg-white shadow-lg shadow-slate-900/5">
      <div className="flex flex-col gap-3 border-b border-slate-200 p-4">
        <div>
          <p className="text-xs font-bold uppercase tracking-[0.16em] text-uiussc-orange">Attendance</p>
          <h2 className="mt-1 text-xl font-extrabold text-uiussc-charcoal">Member attendance table</h2>
        </div>
        <form method="get" className="grid gap-2 sm:grid-cols-2 xl:grid-cols-[1fr_auto_auto_auto]">
          <input type="hidden" name="module" value="attendance" />
          <input type="hidden" name="attendanceType" value={attendanceType} />
          {attendanceEventId && <input type="hidden" name="eventId" value={attendanceEventId} />}
          <label className="grid gap-1 text-xs font-bold text-slate-600">
            Search members
            <input name="search" defaultValue={search} placeholder="Name, serial, or student ID" className={controlClass} />
          </label>
          <label className="grid gap-1 text-xs font-bold text-slate-600">
            Member type
            <select name="memberType" defaultValue={memberType} className={controlClass}>
              <option value="all">All members</option>
              <option value="general">General</option>
              <option value="panel">Panel</option>
            </select>
          </label>
          <label className="grid gap-1 text-xs font-bold text-slate-600">
            Department
            <select name="department" defaultValue={department} className={controlClass}>
              <option value="all">All departments</option>
              {departments.map((item) => <option key={item} value={item}>{item}</option>)}
            </select>
          </label>
          <button type="submit" className="min-h-10 self-end rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white">Apply</button>
        </form>
      </div>

      {!attendanceEventId ? (
        <div className="p-6 text-sm font-bold text-slate-600">Select or create an attendance event to load members.</div>
      ) : (
        <form action={formAction}>
          <input type="hidden" name="eventId" value={attendanceEventId} />
          <input type="hidden" name="attendanceType" value={attendanceType} />
          <input type="hidden" name="records" value={JSON.stringify(records.map((record) => {
            const member = members.find((item) => item.volunteerProfileId === record.memberId)
            return {
              memberId: record.memberId,
              present: record.status === 'present',
              absent: record.status === 'absent',
              remarks: record.remarks,
              correctionReason: record.correctionReason,
              expectedUpdatedAt: member?.updatedAt ?? null,
              slotStart: record.slotStart || null,
              slotEnd: record.slotEnd || null,
            }
          }))} />
          <div className="max-h-[38rem] overflow-auto">
            <table className="w-full min-w-[1100px] text-left">
              <thead className="sticky top-0 bg-slate-50 text-xs font-extrabold uppercase tracking-[0.12em] text-slate-500">
                <tr>
                  <th className="px-3 py-3">Serial</th>
                  <th className="px-3 py-3">Picture</th>
                  <th className="px-3 py-3">Name</th>
                  <th className="px-3 py-3">Member ID / Student ID</th>
                  {attendanceType === 'booth' && <th className="px-3 py-3">Booth Time</th>}
                  <th className="px-3 py-3">Present</th>
                  <th className="px-3 py-3">Absent</th>
                  <th className="px-3 py-3">Remarks</th>
                  <th className="px-3 py-3">Last Updated</th>
                </tr>
              </thead>
              <tbody>
                {members.map((member) => (
                  <AttendanceRow
                    key={member.volunteerProfileId}
                    member={member}
                    canManage={canManage}
                    canCorrect={canCorrect}
                    attendanceType={attendanceType}
                    highlight={highlightMemberId === member.volunteerProfileId}
                    draft={drafts[member.volunteerProfileId] ?? emptyDraft(member)}
                    onChange={(draft) => {
                      setDrafts((current) => ({ ...current, [member.volunteerProfileId]: draft }))
                      setDirtyMemberIds((current) => new Set(current).add(member.volunteerProfileId))
                    }}
                  />
                ))}
              </tbody>
            </table>
          </div>
          <div className="sticky bottom-0 flex flex-col gap-3 border-t border-slate-200 bg-white p-4 sm:flex-row sm:items-center sm:justify-between">
            <p className="text-sm font-semibold text-slate-600">Showing {members.length} of {totalCount} member(s). Page {currentPage} of {maxPage}.</p>
            <div className="flex flex-wrap gap-2">
              {currentPage > 1 && <Link href={pageHref(currentPage - 1, props)} className={pageLinkClass}>Previous</Link>}
              {currentPage < maxPage && <Link href={pageHref(currentPage + 1, props)} className={pageLinkClass}>Next</Link>}
              {(canManage || canCorrect) && (
                <button type="submit" disabled={isPending || records.length === 0} className="rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white transition hover:bg-[#e85d00] disabled:opacity-60">
                  {isPending ? 'Saving...' : `Save ${records.length || ''} Attendance`}
                </button>
              )}
            </div>
          </div>
          {state.message && <p className={`px-4 pb-4 text-sm font-bold ${state.status === 'success' ? 'text-emerald-700' : 'text-red-700'}`} role={state.status === 'error' ? 'alert' : 'status'}>{state.message}</p>}
        </form>
      )}
    </section>
  )
}

function emptyDraft(member: VolunteerAttendanceMember): AttendanceDraft {
  return {
    memberId: member.volunteerProfileId,
    status: member.attendanceStatus,
    remarks: member.remarks ?? '',
    correctionReason: '',
    slotStart: member.boothStartAt ?? '',
    slotEnd: member.boothEndAt ?? '',
  }
}

function createDrafts(members: VolunteerAttendanceMember[]){
  return Object.fromEntries(members.map((member) => [member.volunteerProfileId, emptyDraft(member)]))
}

function pageHref(page: number, props: AttendanceTableProps){
  const params = new URLSearchParams({ module: 'attendance', attendanceType: props.attendanceType, page: String(page) })
  if(props.attendanceEventId) params.set('eventId', props.attendanceEventId)
  if(props.search) params.set('search', props.search)
  if(props.memberType !== 'all') params.set('memberType', props.memberType)
  if(props.department !== 'all') params.set('department', props.department)
  return `/staff/volunteer/dashboard?${params.toString()}`
}

const controlClass = 'min-h-10 rounded-md border border-slate-200 px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const pageLinkClass = 'rounded-md border border-slate-200 px-3 py-2 text-sm font-bold focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
