export type PerformanceDashboardSummary = {
  totalEvaluated: number
  averageScore: number
  excellentPerformers: number
  reviewRequired: number
}

export type DepartmentPerformance = {
  departmentId: string | null
  departmentName: string
  memberCount: number
  averageScore: number
  taskScore: number
  attendanceScore: number
  reviewRequired: number
}

export type PerformanceDashboardAnalytics = {
  periodId: string | null
  summary: PerformanceDashboardSummary
  departments: DepartmentPerformance[]
}

export type MemberKpiReview = {
  member: {
    profileId: string
    fullName: string
    studentId: string | null
    positionName: string
    positionStart: string | null
    departmentName: string
    joinDate: string | null
  }
  period: {
    id: string
    name: string
    startDate: string
    endDate: string
    status: string
  }
  evaluation: {
    id: string
    totalRequiredSessions: number
    attendedSessions: number
    attendancePercentage: number
    attendanceScore: number
    assignedTasks: number
    completedTasks: number
    onTimeTasks: number
    delayedTasks: number
    approvedSubmissions: number
    revisionRequests: number
    rejectedSubmissions: number
    taskCompletionScore: number
    deadlineScore: number
    qualityScore: number
    taskScore: number
    contributionScore: number
    finalScore: number
    grade: string
    calculatedAt: string
  }
  contributionReviews: Array<{
    id: string
    reviewerId: string
    reviewerName: string
    leadershipScore: number
    teamworkScore: number
    initiativeScore: number
    problemSolvingScore: number
    reason: string
    updatedAt: string
  }>
  reviewNotes: Array<{
    id: string
    reviewerName: string
    comment: string
    createdAt: string
  }>
  timeline: Array<{
    eventId: string
    eventTitle: string
    eventDate: string
    role: string
    assignedTasks: number
    completedTasks: number
    approvedTasks: number
    delayedTasks: number
    revisionCount: number
    contributionStatus: string
  }>
  trends: Array<{
    periodId: string
    periodName: string
    finalScore: number
    grade: string
    calculatedAt: string
  }>
  performanceReviews: Array<{
    id: string
    periodId: string
    periodName: string
    reviewerId: string
    reviewerName: string
    recommendation: PerformanceRecommendation
    reason: string
    createdAt: string
    updatedAt: string
  }>
  improvementPlans: Array<{
    id: string
    reviewId: string
    issue: string
    actionPlan: string
    assignedReviewerId: string
    assignedReviewerName: string
    reviewDate: string
    status: ImprovementPlanStatus
    createdAt: string
    updatedAt: string
  }>
}

export type PerformanceRecommendation =
  | 'continue_position'
  | 'improvement_required'
  | 'position_change_recommended'
  | 'role_end_recommended'

export type ImprovementPlanStatus = 'active' | 'completed' | 'closed'

export type PerformanceReviewer = {
  profileId: string
  fullName: string
  positionName: string
}
