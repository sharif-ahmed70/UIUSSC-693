export type KpiPeriod = {
  id: string
  name: string
  startDate: string
  endDate: string
  status: string
}

export type KpiMember = {
  profileId: string
  fullName: string
  studentId: string | null
  departmentName: string | null
  positionName: string | null
}

export type KpiEvaluationSummary = {
  id: string
  profileId: string
  periodId: string
  attendanceScore: number
  taskScore: number
  contributionScore: number
  finalScore: number
  grade: string
  calculatedAt: string
}

export type PerformanceKpiData = {
  canView: boolean
  canReview: boolean
  canManage: boolean
  periods: KpiPeriod[]
  selectedPeriod: KpiPeriod | null
  members: KpiMember[]
  evaluations: KpiEvaluationSummary[]
  departments: Array<{ id: string; name: string }>
  positions: Array<{ id: string; name: string }>
  totalMembers: number
}
