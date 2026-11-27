import 'server-only'

import { notFound } from 'next/navigation'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { getStaffAccessContext } from '@/features/staff/queries/getStaffAccessContext'
import type {
  BloodAssignmentOverview,
  CommitteeMemberOverview,
  VolunteerAttendanceMember,
  VolunteerDashboardData,
  VolunteerDashboardEvent,
  VolunteerDashboardNotification,
  VolunteerDashboardTask,
  VolunteerMetrics,
} from './types'

type UntypedSupabase = {
  rpc: (name: string, args?: Record<string, unknown>) => Promise<{ data: unknown; error: { message?: string; code?: string } | null }>
  from: (table: string) => {
    select: (columns: string) => {
      eq: (column: string, value: string) => {
        maybeSingle: () => Promise<{ data: unknown; error: unknown }>
        order?: never
      }
      order: (column: string, options?: { ascending?: boolean }) => {
        limit: (limit: number) => Promise<{ data: unknown; error: unknown }>
      }
    }
  }
}

function logDashboardError(context: string, error: { message?: string; code?: string } | null){
  if(error){
    console.error('[volunteer-dashboard]', context, { code: error.code ?? 'unknown' })
  }
}

function toEvent(row: Record<string, unknown>): VolunteerDashboardEvent {
  return {
    attendanceEventId: (row.attendance_event_id as string | null) ?? null,
    departmentId: row.department_id as string,
    departmentName: row.department_name as string,
    eventId: (row.source_event_id as string | null) ?? null,
    title: row.name as string,
    eventDate: row.event_date as string,
    eventKind: row.event_kind as string,
    location: (row.location as string | null) ?? null,
    status: row.status as string,
    source: 'volunteer_event',
  }
}

function toMember(row: Record<string, unknown>): VolunteerAttendanceMember {
  const status = String(row.attendance_status ?? 'unmarked')
  const boothStartDate = row.booth_start_date as string | null
  const boothStartTime = row.booth_start_time as string | null
  const boothEndDate = row.booth_end_date as string | null
  const boothEndTime = row.booth_end_time as string | null
  return {
    attendanceRecordId: null,
    volunteerProfileId: row.member_id as string,
    serialNumber: Number(row.member_serial ?? 0),
    pictureUrl: (row.picture as string | null) ?? null,
    fullName: row.full_name as string,
    studentId: (row.student_id as string | null) ?? null,
    academicDepartment: (row.department as string | null) ?? null,
    memberType: row.member_type === 'Panel' ? 'Panel' : 'General',
    attendanceStatus: status === 'present' ? 'present' : status === 'absent' ? 'absent' : 'unmarked',
    remarks: (row.remarks as string | null) ?? null,
    timeSlot: boothStartDate && boothStartTime && boothEndDate && boothEndTime
      ? `${boothStartDate} ${boothStartTime} - ${boothEndDate} ${boothEndTime}`
      : null,
    boothAssignmentId: (row.booth_assignment_id as string | null) ?? null,
    dutyTitle: null,
    dutyLocation: null,
    boothStartAt: boothStartDate && boothStartTime ? `${boothStartDate}T${boothStartTime}+06:00` : null,
    boothEndAt: boothEndDate && boothEndTime ? `${boothEndDate}T${boothEndTime}+06:00` : null,
    updatedAt: (row.record_updated_at as string | null) ?? null,
    version: Number(row.record_version ?? 0),
    boothRecords: ((row.booth_slot_history ?? []) as Record<string, unknown>[]).map((record) => ({
      id: String(record.id),
      location: String(record.location ?? 'Booth'),
      timeslot: `${String(record.startAt ?? '')} - ${String(record.endAt ?? '')}`,
      startsAt: (record.startAt as string | null) ?? null,
      endsAt: (record.endAt as string | null) ?? null,
      status: record.status === 'absent' ? 'absent' : record.status === 'present' ? 'present' : 'unmarked',
      remarks: (record.remarks as string | null) ?? null,
      recordedAt: String(record.recordedAt),
    })),
  }
}

function emptyMetrics(): VolunteerMetrics {
  return {
    totalMembers: 0,
    presentCount: 0,
    absentCount: 0,
    unmarkedCount: 0,
    mostActiveMember: null,
    mostActiveMemberId: null,
    mostIrregularMember: null,
    mostIrregularMemberId: null,
  }
}

function toMetrics(row: Record<string, unknown> | null): VolunteerMetrics {
  if(!row) return emptyMetrics()

  return {
    totalMembers: Number(row.total_members ?? 0),
    presentCount: Number(row.present_count ?? 0),
    absentCount: Number(row.absent_count ?? 0),
    unmarkedCount: Number(row.unmarked_count ?? 0),
    mostActiveMember: (row.most_active_member as string | null) ?? null,
    mostActiveMemberId: (row.most_active_member_id as string | null) ?? null,
    mostIrregularMember: (row.most_irregular_member as string | null) ?? null,
    mostIrregularMemberId: (row.most_irregular_member_id as string | null) ?? null,
  }
}

function toTask(row: Record<string, unknown>): VolunteerDashboardTask {
  return {
    taskId: row.task_id as string,
    taskName: row.task_name as string,
    assignedTo: row.assigned_to as string,
    status: row.status as string,
    priority: row.priority as string,
    progressPercent: Number(row.progress_percent ?? 0),
    deadline: (row.deadline as string | null) ?? null,
  }
}

function toCommittee(row: Record<string, unknown>): CommitteeMemberOverview {
  return {
    committeeId: row.committee_id as string,
    committeeName: row.committee_name as string,
    sessionLabel: row.session_label as string,
    committeeStatus: row.committee_status as string,
    memberName: row.member_name as string,
    positionName: row.position_name as string,
    memberStatus: row.member_status as string,
    startDate: (row.start_date as string | null) ?? null,
    endDate: (row.end_date as string | null) ?? null,
  }
}

function toBlood(row: Record<string, unknown>): BloodAssignmentOverview {
  return {
    assignmentId: row.assignment_id as string,
    requestId: row.request_id as string,
    actionLabel: (row.action_label as string | null) ?? null,
    assignmentStatus: row.assignment_status as string,
    assignedTo: row.assigned_to as string,
    bloodGroup: row.blood_group as string,
    hospitalName: row.hospital_name as string,
    neededAt: row.needed_at as string,
    dueAt: (row.due_at as string | null) ?? null,
  }
}

function toNotification(row: Record<string, unknown>): VolunteerDashboardNotification {
  return {
    id: row.id as string,
    title: row.title as string,
    body: row.message as string,
    category: row.category as string,
    severity: row.priority as string,
    targetUrl: (row.action_url as string | null) ?? null,
    createdAt: row.created_at as string,
  }
}

export async function getVolunteerDashboardData({
  eventId,
  attendanceType = 'meeting',
  search,
  memberType,
  department: departmentFilter,
  page = 1,
}: {
  eventId?: string | null
  attendanceType?: 'meeting' | 'booth'
  search?: string | null
  memberType?: string | null
  department?: string | null
  page?: number
}): Promise<VolunteerDashboardData> {
  const [access, supabase] = await Promise.all([
    getStaffAccessContext(),
    createServerSupabaseClient(),
  ])
  const untyped = supabase as unknown as UntypedSupabase

  const { data: departmentData } = await supabase
    .from('club_departments')
    .select('id,name,slug')
    .eq('slug', 'volunteer-management')
    .maybeSingle()

  const department = departmentData ?? access.approvedMemberships.find((membership) => membership.department.slug === 'volunteer-management')?.department ?? access.primaryMembership?.department

  if(!department){
    notFound()
  }

  const [eventsResult, viewDepartmentResult, manageDepartmentResult] = await Promise.all([
    untyped.rpc('fetch_attendance_sessions', { p_event_kind: attendanceType }),
    untyped.rpc('can_view_attendance_department', { p_department_id: department.id }),
    untyped.rpc('can_manage_attendance_department', { p_department_id: department.id }),
  ])
  const { data: eventsData, error: eventsError } = eventsResult
  logDashboardError('fetch_canonical_attendance_events', eventsError)
  const events = ((eventsData ?? []) as Record<string, unknown>[]).map(toEvent)

  if(viewDepartmentResult.data !== true && events.length === 0){
    notFound()
  }

  const selectedEvent = events.find((event) => event.attendanceEventId === eventId) ?? events[0] ?? null

  const selectedAttendanceEventId = selectedEvent?.attendanceEventId ?? null
  const manageEventResult = selectedAttendanceEventId
    ? await untyped.rpc('can_manage_attendance_event', { p_attendance_event_id: selectedAttendanceEventId })
    : { data: false, error: null }
  const canManageAttendance = manageEventResult.data === true
  const correctEventResult = selectedAttendanceEventId
    ? await untyped.rpc('can_correct_attendance_event', { p_attendance_event_id: selectedAttendanceEventId })
    : { data: false, error: null }
  const canCorrectAttendance = correctEventResult.data === true
  const canCreateAttendanceEvent = manageDepartmentResult.data === true

  const [membersResult, metricsResult, tasksResult, committeeResult, bloodResult, notificationsResult] = await Promise.all([
    selectedAttendanceEventId ? untyped.rpc('fetch_attendance_roster', {
      p_attendance_event_id: selectedAttendanceEventId,
      p_search: search?.trim() || null,
      p_member_type: memberType && memberType !== 'all' ? memberType : null,
      p_department: departmentFilter && departmentFilter !== 'all' ? departmentFilter : null,
      p_page: Math.max(page, 1),
      p_page_size: 50,
    }) : Promise.resolve({ data: [], error: null }),
    selectedAttendanceEventId ? untyped.rpc('fetch_attendance_metrics', { event_id: selectedAttendanceEventId }) : Promise.resolve({ data: [], error: null }),
    Promise.resolve({ data: [], error: null }),
    untyped.rpc('get_committee_members', { p_department_id: department.id }),
    untyped.rpc('get_blood_assignments', { p_department_id: department.id }),
    untyped
      .from('notifications')
      .select('id,title,message,category,priority,action_url,created_at')
      .order('created_at', { ascending: false })
      .limit(8),
  ])

  logDashboardError('fetch_event_members', membersResult.error)
  logDashboardError('fetch_attendance_metrics', metricsResult.error)
  logDashboardError('get_event_tasks', tasksResult.error)
  logDashboardError('get_committee_members', committeeResult.error)
  logDashboardError('get_blood_assignments', bloodResult.error)

  const metricsRows = (metricsResult.data ?? []) as Record<string, unknown>[]
  const members = ((membersResult.data ?? []) as Record<string, unknown>[]).map(toMember)

  if(attendanceType === 'booth' && selectedEvent?.eventId && members.length > 0){
    const assignmentIds = members
      .map((member) => member.boothAssignmentId)
      .filter((id): id is string => Boolean(id))

    if(assignmentIds.length > 0){
      const { data: assignmentData } = await supabase
        .from('event_volunteer_assignments')
        .select('id,duty_title,location')
        .in('id', assignmentIds)
      const assignmentById = new Map((assignmentData ?? []).map((assignment) => [assignment.id, assignment]))

      members.forEach((member) => {
        const assignment = member.boothAssignmentId ? assignmentById.get(member.boothAssignmentId) : null
        member.dutyTitle = assignment?.duty_title ?? 'Booth duty'
        member.dutyLocation = assignment?.location ?? selectedEvent.location
      })
    }
  }

  return {
    department,
    canCreateAttendanceEvent,
    canManageAttendance,
    canCorrectAttendance,
    events,
    selectedEvent,
    members,
    rosterTotal: Number(((membersResult.data ?? []) as Record<string, unknown>[])[0]?.total_count ?? 0),
    rosterPage: Math.max(page, 1),
    rosterPageSize: 50,
    rosterSearch: search?.trim() ?? '',
    rosterMemberType: memberType ?? 'all',
    rosterDepartment: departmentFilter ?? 'all',
    rosterAvailable: !membersResult.error,
    metrics: toMetrics(metricsRows[0] ?? null),
    tasks: ((tasksResult.data ?? []) as Record<string, unknown>[]).map(toTask),
    committeeMembers: ((committeeResult.data ?? []) as Record<string, unknown>[]).map(toCommittee),
    bloodAssignments: ((bloodResult.data ?? []) as Record<string, unknown>[]).map(toBlood),
    notifications: ((notificationsResult.data ?? []) as Record<string, unknown>[]).map(toNotification),
  }
}
