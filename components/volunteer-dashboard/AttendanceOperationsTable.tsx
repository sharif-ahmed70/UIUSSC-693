'use client'

import Link from 'next/link'
import { useActionState, useEffect, useState } from 'react'
import { departments } from '@/data/membership'
import { submitVolunteerAttendanceAction, type VolunteerDashboardActionState } from '@/features/volunteer-dashboard/actions'
import type { VolunteerAttendanceMember } from '@/features/volunteer-dashboard/types'
import AttendanceMobileCard from './AttendanceMobileCard'
import AttendanceRow, { type AttendanceDraft } from './AttendanceRow'

const initialState: VolunteerDashboardActionState = { status: 'idle' }

type Props = {
  attendanceEventId: string | null
  attendanceType: 'meeting' | 'booth'
  members: VolunteerAttendanceMember[]
  canManage: boolean
  canCorrect: boolean
  totalCount: number
  page: number
  pageSize: number
  search: string
  memberType: string
  department: string
  available: boolean
}

export default function AttendanceOperationsTable(props: Props){
  const { attendanceEventId, attendanceType, members, canManage, canCorrect, totalCount, page, pageSize, search, memberType, department, available } = props
  const [state, formAction, isPending] = useActionState(submitVolunteerAttendanceAction, initialState)
  const [dirtyIds, setDirtyIds] = useState<Set<string>>(() => new Set())
  const [drafts, setDrafts] = useState<Record<string, AttendanceDraft>>(() => createDrafts(members))

  useEffect(() => {
    setDrafts(createDrafts(members))
    setDirtyIds(new Set())
  }, [members])

  useEffect(() => {
    if(state.status === 'success') setDirtyIds(new Set())
  }, [state.status])

  const changedRecords = Array.from(dirtyIds).map((id) => drafts[id]).filter((draft): draft is AttendanceDraft => Boolean(draft))
  const maxPage = Math.max(Math.ceil(totalCount / pageSize), 1)
  const currentPage = Math.min(page, maxPage)

  return (
    <section className="overflow-hidden rounded-md border border-slate-200 bg-white shadow-lg shadow-slate-900/5">
      <div className="border-b border-slate-200 p-4">
        <div className="flex flex-col gap-2 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <p className="text-xs font-bold uppercase tracking-[0.16em] text-uiussc-orange">Attendance roster</p>
            <h2 className="mt-1 text-xl font-extrabold text-uiussc-charcoal">{attendanceType === 'booth' ? 'Assigned booth volunteers' : 'Meeting members'}</h2>
          </div>
          <div className="flex flex-wrap gap-2 text-xs font-bold">
            <span className={`rounded-full px-3 py-1 ${canManage ? 'bg-emerald-50 text-emerald-700' : 'bg-slate-100 text-slate-500'}`}>Mark: {canManage ? 'Allowed' : 'Read only'}</span>
            <span className={`rounded-full px-3 py-1 ${canCorrect ? 'bg-amber-50 text-amber-800' : 'bg-slate-100 text-slate-500'}`}>Correct: {canCorrect ? 'Allowed' : 'Restricted'}</span>
          </div>
        </div>

        <form method="get" className="mt-4 grid gap-2 sm:grid-cols-2 xl:grid-cols-[1fr_auto_auto_auto]">
          <input type="hidden" name="attendanceType" value={attendanceType} />
          {attendanceEventId && <input type="hidden" name="eventId" value={attendanceEventId} />}
          <label className="grid gap-1 text-xs font-bold text-slate-600">Name, student ID, or serial<input name="search" defaultValue={search} className={controlClass} placeholder="Search roster" /></label>
          <label className="grid gap-1 text-xs font-bold text-slate-600">Member type<select name="memberType" defaultValue={memberType} className={controlClass}><option value="all">All members</option><option value="general">General</option><option value="panel">Panel</option></select></label>
          <label className="grid gap-1 text-xs font-bold text-slate-600">Department<select name="department" defaultValue={department} className={controlClass}><option value="all">All departments</option>{departments.map((item) => <option key={item} value={item}>{item}</option>)}</select></label>
          <button type="submit" className="min-h-11 self-end rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Apply filters</button>
        </form>
      </div>

      {!available ? <Message tone="error">Attendance roster could not be loaded. Refresh or select another session.</Message>
        : !attendanceEventId ? <Message>Select an attendance session to load its roster.</Message>
        : members.length === 0 ? <Message>No members match this session and filter combination.</Message>
        : <form action={formAction}>
          <input type="hidden" name="eventId" value={attendanceEventId} />
          <input type="hidden" name="attendanceType" value={attendanceType} />
          <input type="hidden" name="records" value={JSON.stringify(changedRecords.map((draft) => {
            const member = members.find((item) => item.volunteerProfileId === draft.memberId)
            return { memberId: draft.memberId, present: draft.status === 'present', absent: draft.status === 'absent', remarks: draft.remarks, correctionReason: draft.correctionReason, expectedUpdatedAt: member?.updatedAt ?? null, slotStart: draft.slotStart || null, slotEnd: draft.slotEnd || null, slotLocation: member?.dutyLocation ?? null }
          }))} />

          <div className="hidden max-h-[42rem] overflow-auto md:block">
            <table className="w-full min-w-[1050px] text-left">
              <thead className="sticky top-0 bg-slate-50 text-xs font-extrabold uppercase tracking-[0.1em] text-slate-500"><tr><th className="px-3 py-3">Serial</th><th className="px-3 py-3">Picture</th><th className="px-3 py-3">Name</th><th className="px-3 py-3">Student ID</th>{attendanceType === 'booth' && <th className="px-3 py-3">Duty / Slot</th>}<th className="px-3 py-3">Present</th><th className="px-3 py-3">Absent</th><th className="px-3 py-3">Remarks</th><th className="px-3 py-3">Updated</th></tr></thead>
              <tbody>{members.map((member) => <AttendanceRow key={member.volunteerProfileId} member={member} canManage={canManage} canCorrect={canCorrect} attendanceType={attendanceType} highlight={false} draft={drafts[member.volunteerProfileId] ?? emptyDraft(member)} onChange={(draft) => updateDraft(member.volunteerProfileId, draft, setDrafts, setDirtyIds)} />)}</tbody>
            </table>
          </div>
          <div className="grid gap-3 bg-slate-50 p-3 md:hidden">{members.map((member) => <AttendanceMobileCard key={member.volunteerProfileId} member={member} canManage={canManage} canCorrect={canCorrect} attendanceType={attendanceType} draft={drafts[member.volunteerProfileId] ?? emptyDraft(member)} onChange={(draft) => updateDraft(member.volunteerProfileId, draft, setDrafts, setDirtyIds)} />)}</div>

          <div className="sticky bottom-0 flex flex-col gap-3 border-t border-slate-200 bg-white p-4 sm:flex-row sm:items-center sm:justify-between">
            <p className="text-sm font-semibold text-slate-600">{totalCount} result(s) / Page {currentPage} of {maxPage}</p>
            <div className="flex flex-wrap gap-2">
              {currentPage > 1 && <Link href={pageHref(currentPage - 1, props)} className={pageClass}>Previous</Link>}
              {currentPage < maxPage && <Link href={pageHref(currentPage + 1, props)} className={pageClass}>Next</Link>}
              {(canManage || canCorrect) && <button type="submit" disabled={isPending || changedRecords.length === 0} className="min-h-11 rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20 disabled:cursor-not-allowed disabled:opacity-50">{isPending ? 'Saving...' : `Save ${changedRecords.length} Change${changedRecords.length === 1 ? '' : 's'}`}</button>}
            </div>
          </div>
          {state.message && <p className={`px-4 pb-4 text-sm font-bold ${state.status === 'success' ? 'text-emerald-700' : 'text-red-700'}`} role={state.status === 'error' ? 'alert' : 'status'}>{state.message}</p>}
        </form>}
    </section>
  )
}

function Message({ children, tone = 'neutral' }: { children: string; tone?: 'neutral' | 'error' }){ return <div className={`p-8 text-center text-sm font-bold ${tone === 'error' ? 'text-red-700' : 'text-slate-600'}`} role={tone === 'error' ? 'alert' : 'status'}>{children}</div> }
function emptyDraft(member: VolunteerAttendanceMember): AttendanceDraft { return { memberId: member.volunteerProfileId, status: member.attendanceStatus, remarks: member.remarks ?? '', correctionReason: '', slotStart: member.boothStartAt ?? '', slotEnd: member.boothEndAt ?? '' } }
function createDrafts(members: VolunteerAttendanceMember[]){ return Object.fromEntries(members.map((member) => [member.volunteerProfileId, emptyDraft(member)])) }
function updateDraft(id: string, draft: AttendanceDraft, setDrafts: React.Dispatch<React.SetStateAction<Record<string, AttendanceDraft>>>, setDirtyIds: React.Dispatch<React.SetStateAction<Set<string>>>){ setDrafts((current) => ({ ...current, [id]: draft })); setDirtyIds((current) => new Set(current).add(id)) }
function pageHref(page: number, props: Props){ const params = new URLSearchParams({ attendanceType: props.attendanceType, page: String(page) }); if(props.attendanceEventId) params.set('eventId', props.attendanceEventId); if(props.search) params.set('search', props.search); if(props.memberType !== 'all') params.set('memberType', props.memberType); if(props.department !== 'all') params.set('department', props.department); return `/staff/volunteer/attendance?${params.toString()}` }
const controlClass = 'min-h-11 rounded-md border border-slate-200 px-3 py-2 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const pageClass = 'inline-flex min-h-11 items-center rounded-md border border-slate-200 px-3 py-2 text-sm font-bold focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
