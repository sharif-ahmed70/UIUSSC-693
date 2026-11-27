import type { PublicEvent } from '@/features/events/types'
import type { PublicGalleryItem } from '@/features/gallery/types'
import type { PublicNotice } from '@/features/notices/types'
import type { NotificationRow } from '@/features/notifications/queries'
import type { EventDuty } from '@/features/event-volunteers/types'

export type CommunityDashboardData = {
  events: PublicEvent[]
  notices: PublicNotice[]
  activities: PublicGalleryItem[]
  contentAvailable: boolean
}

export type MemberAttendanceHistory = {
  recordId: string
  activityName: string
  activityDate: string
  attendanceType: string
  attendanceStatus: string
  remarks: string | null
}

export type MemberParticipationHistory = {
  registrationId: string
  eventId: string
  eventTitle: string
  eventSlug: string
  eventDate: string
  registrationStatus: string
  registeredAt: string
  attendanceStatus: string
  participationRole: string
}

export type MemberActivitySummary = {
  eventsParticipated: number
  attendancePercentage: number | null
  volunteerActivities: number
  achievements: number | null
}

export type MemberJourneyMilestone = {
  id: string
  title: string
  description: string
  date: string
}

export type MemberDashboardData = CommunityDashboardData & {
  attendance: MemberAttendanceHistory[]
  participation: MemberParticipationHistory[]
  notifications: NotificationRow[]
  registrationStatusByEventId: Record<string, string>
  activitySummary: MemberActivitySummary
  journey: MemberJourneyMilestone[]
  historyAvailable: boolean
  notificationsAvailable: boolean
  eventDuties: EventDuty[]
  eventDutiesAvailable: boolean
}
