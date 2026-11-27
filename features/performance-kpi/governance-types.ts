export type PerformanceGovernanceDashboard = {
  periodId: string | null
  periodStatus: string | null
  actionCenter: {
    waitingForReview: number
    activeImprovementPlans: number
    pendingFinalization: number
    failedImprovementPlans: number
    recognitionOpportunities: number
  }
}

export type MemberKpiGovernance = {
  meetings: Array<{
    id: string
    periodId: string
    periodName: string
    meetingDate: string
    attendees: string[]
    discussionSummary: string
    decision: string
    createdByName: string
    createdAt: string
  }>
  recognitions: Array<{
    id: string
    periodId: string | null
    periodName: string | null
    recognitionType: string
    title: string
    description: string
    givenByName: string
    createdAt: string
  }>
  correctionRequests: Array<{
    id: string
    evaluationId: string
    periodName: string
    reason: string
    requestedChanges: Record<string, unknown>
    status: string
    reviewReason: string | null
    createdAt: string
  }>
  reEvaluations: Array<{
    id: string
    previousPeriod: string
    previousScore: number
    currentPeriod: string
    currentScore: number
    result: string
    createdAt: string
  }>
}

export type AdvisorPerformanceSummary = {
  year: number
  totalEvaluatedMembers: number
  evaluationCount: number
  averageKpi: number
  averageAttendanceScore: number
  averageTaskScore: number
  activityContributionCount: number
  improvementPlanCount: number
  completedImprovementPlans: number
  recognitionCount: number
  departments: Array<{
    department_name: string
    member_evaluations: number
    average_kpi: number
    attendance_score: number
    task_score: number
  }>
}
