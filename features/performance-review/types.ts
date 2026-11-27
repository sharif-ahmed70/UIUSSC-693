export type MemberPerformanceTimelineItem = {
  eventId: string
  eventTitle: string
  eventDate: string
  departmentName: string
  positionName: string
  departmentRole: string
  assignedTasks: number
  completedTasks: number
  approvedTasks: number
  delayedTasks: number
  rejectedTasks: number
  revisionCount: number
  totalWeight: number
  approvedWeight: number
  averageCompletionSeconds: number
}

export type PositionReviewFoundation = {
  profileId: string
  memberName: string
  periodLabel: string
  fromDate: string
  toDate: string
  positionName: string
  positionSlug: string | null
  attendance: {
    total: number
    present: number
    absent: number
    attendanceRate: number
  }
  taskPerformance: {
    assignedTasks: number
    completedTasks: number
    approvedTasks: number
    delayedTasks: number
    rejectedTasks: number
    revisionCount: number
    averageCompletionSeconds: number
    approvalRate: number
    totalWeight: number
    approvedWeight: number
  }
  contribution: {
    eventsParticipated: number
  }
  timeline: MemberPerformanceTimelineItem[]
}
