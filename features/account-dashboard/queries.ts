import 'server-only'

import { getUpcomingEvents } from '@/features/events/queries/getUpcomingEvents'
import { getPublishedGalleryItems } from '@/features/gallery/queries/getPublishedGalleryItems'
import { getPublishedNotices } from '@/features/notices/queries/getPublishedNotices'
import { getNotifications } from '@/features/notifications/queries'
import { getMyEventDuties } from '@/features/event-volunteers/queries'
import type {
  CommunityDashboardData,
  MemberAttendanceHistory,
  MemberActivitySummary,
  MemberDashboardData,
  MemberJourneyMilestone,
  MemberParticipationHistory,
} from './types'
import { createServerSupabaseClient } from '@/lib/supabase/server'

type AttendanceRow = {
  record_id: string
  activity_name: string
  activity_date: string
  attendance_type: string
  attendance_status: string
  remarks: string | null
}

type ParticipationRow = {
  registration_id: string
  event_id: string
  event_title: string
  event_slug: string
  event_date: string
  registration_status: string
  registered_at: string
}

type MemberHistoryRpcClient = {
  rpc: {
    (
      name: 'get_my_member_attendance_history',
      args: { p_limit: number },
    ): PromiseLike<{ data: AttendanceRow[] | null; error: { code?: string } | null }>
    (
      name: 'get_my_member_participation_history',
      args: { p_limit: number },
    ): PromiseLike<{ data: ParticipationRow[] | null; error: { code?: string } | null }>
  }
}

export async function getCommunityDashboardData(): Promise<CommunityDashboardData> {
  const [eventResult, noticeResult, activityResult] = await Promise.all([
    getUpcomingEvents(3),
    getPublishedNotices(),
    getPublishedGalleryItems(4),
  ])

  return {
    events: eventResult.data ?? [],
    notices: (noticeResult.data ?? []).slice(0, 3),
    activities: activityResult.data ?? [],
    contentAvailable: !eventResult.error && !noticeResult.error && !activityResult.error,
  }
}

export async function getMemberDashboardData(joinedAt: string | null): Promise<MemberDashboardData> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as MemberHistoryRpcClient
  const [community, attendanceResult, participationResult, notificationResult, eventDutyResult] = await Promise.all([
    getCommunityDashboardData(),
    rpc.rpc('get_my_member_attendance_history', { p_limit: 100 }),
    rpc.rpc('get_my_member_participation_history', { p_limit: 100 }),
    getNotifications(),
    getMyEventDuties(),
  ])

  if(attendanceResult.error){
    console.error('[member-dashboard] attendance unavailable', { code: attendanceResult.error.code ?? 'unknown' })
  }

  if(participationResult.error){
    console.error('[member-dashboard] participation unavailable', { code: participationResult.error.code ?? 'unknown' })
  }

  const attendance = (attendanceResult.data ?? []).map((row) => ({
      recordId: row.record_id,
      activityName: row.activity_name,
      activityDate: row.activity_date,
      attendanceType: row.attendance_type,
      attendanceStatus: row.attendance_status,
      remarks: row.remarks,
    } satisfies MemberAttendanceHistory))
  const participation = (participationResult.data ?? []).map((row) => {
    const attendanceStatus = resolveParticipationAttendance(row, attendance)
    return {
      registrationId: row.registration_id,
      eventId: row.event_id,
      eventTitle: row.event_title,
      eventSlug: row.event_slug,
      eventDate: row.event_date,
      registrationStatus: row.registration_status,
      registeredAt: row.registered_at,
      attendanceStatus,
      participationRole: ['selected', 'attended'].includes(row.registration_status)
        ? 'Volunteer'
        : 'Registered participant',
    } satisfies MemberParticipationHistory
  })
  const memberNotifications = notificationResult.notifications.filter(isMemberNotification)
  const activitySummary = buildActivitySummary(attendance, participation)

  return {
    ...community,
    attendance: attendance.slice(0, 10),
    participation: participation.slice(0, 10),
    notifications: memberNotifications.slice(0, 6),
    registrationStatusByEventId: Object.fromEntries(
      participation.map((entry) => [entry.eventId, entry.registrationStatus]),
    ),
    activitySummary,
    journey: buildMemberJourney(joinedAt, attendance, participation, activitySummary),
    historyAvailable: !attendanceResult.error && !participationResult.error,
    notificationsAvailable: !notificationResult.error,
    eventDuties: eventDutyResult.duties,
    eventDutiesAvailable: eventDutyResult.available,
  }
}

function resolveParticipationAttendance(row: ParticipationRow, attendance: MemberAttendanceHistory[]): string {
  const matching = attendance.filter((entry) => (
    entry.activityDate === row.event_date
    && entry.activityName.trim().toLowerCase() === row.event_title.trim().toLowerCase()
  ))

  if(matching.some((entry) => entry.attendanceStatus === 'present')) return 'present'
  if(matching.some((entry) => entry.attendanceStatus === 'absent')) return 'absent'
  if(row.registration_status === 'attended') return 'present'
  return 'not_recorded'
}

function buildActivitySummary(
  attendance: MemberAttendanceHistory[],
  participation: MemberParticipationHistory[],
): MemberActivitySummary {
  const markedAttendance = attendance.filter((entry) => ['present', 'absent'].includes(entry.attendanceStatus))
  const presentAttendance = markedAttendance.filter((entry) => entry.attendanceStatus === 'present')
  const participatedEventIds = new Set(
    participation
      .filter((entry) => entry.registrationStatus === 'attended' || entry.attendanceStatus === 'present')
      .map((entry) => entry.eventId),
  )

  return {
    eventsParticipated: participatedEventIds.size,
    attendancePercentage: markedAttendance.length > 0
      ? Math.round((presentAttendance.length / markedAttendance.length) * 100)
      : null,
    volunteerActivities: presentAttendance.length,
    achievements: null,
  }
}

function buildMemberJourney(
  joinedAt: string | null,
  attendance: MemberAttendanceHistory[],
  participation: MemberParticipationHistory[],
  summary: MemberActivitySummary,
): MemberJourneyMilestone[] {
  const milestones: MemberJourneyMilestone[] = []

  if(joinedAt){
    milestones.push({
      id: 'joined',
      title: 'Joined UIUSSC',
      description: 'Your General Member journey started.',
      date: joinedAt,
    })
  }

  const firstParticipation = [...participation]
    .filter((entry) => entry.registrationStatus === 'attended' || entry.attendanceStatus === 'present')
    .sort((a, b) => a.eventDate.localeCompare(b.eventDate))[0]
  if(firstParticipation){
    milestones.push({
      id: `participation-${firstParticipation.registrationId}`,
      title: 'First event participation',
      description: firstParticipation.eventTitle,
      date: firstParticipation.eventDate,
    })
  }

  const latestPresentActivity = attendance.find((entry) => entry.attendanceStatus === 'present')
  if(latestPresentActivity){
    milestones.push({
      id: 'activities',
      title: `Completed ${summary.volunteerActivities} volunteer ${summary.volunteerActivities === 1 ? 'activity' : 'activities'}`,
      description: `Latest recorded activity: ${latestPresentActivity.activityName}`,
      date: latestPresentActivity.activityDate,
    })
  }

  return milestones.sort((a, b) => a.date.localeCompare(b.date))
}

function isMemberNotification(notification: Awaited<ReturnType<typeof getNotifications>>['notifications'][number]): boolean {
  const actionUrl = notification.action_url ?? ''
  return !actionUrl.startsWith('/staff')
    && !actionUrl.startsWith('/admin')
    && !['TASK', 'COMMITTEE'].includes(notification.category)
}
