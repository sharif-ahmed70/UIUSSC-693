export type ImpactDashboardFilters = {
  year: number
  month: number | null
  categoryId: string | null
  status: 'all' | 'trusted' | 'draft' | 'submitted' | 'verified' | 'published'
}

export type ImpactDashboardOverview = {
  totalEvents: number
  totalVolunteers: number
  totalVolunteerHours: number
  totalBeneficiaries: number
  totalImpactRecords: number
  publishedActivities: number
}

export type ImpactMonthlyTrend = {
  monthNumber: number
  eventsConducted: number
  volunteerParticipation: number
  beneficiaryCount: number
  volunteerHours: number
}

export type ImpactEventPerformance = {
  eventId: string
  eventName: string
  eventDate: string
  location: string
  status: string
  volunteers: number
  volunteerHours: number
  beneficiaries: number
  budgetUsed: number
  categories: Array<{ id: string; name: string }>
}

export type ImpactCategorySummary = {
  categoryId: string
  categoryName: string
  eventCount: number
  beneficiaryCount: number
  volunteerHours: number
}

export type ImpactSdgSummary = {
  sdgId: string
  goalNumber: number
  name: string
  eventCount: number
  beneficiaryCount: number
  volunteerHours: number
}

export type ImpactDepartmentContribution = {
  departmentId: string
  departmentName: string
  eventsSupported: number
  volunteerHours: number
  completedTasks: number
}

export type ImpactVolunteerContribution = {
  activeVolunteers: number
  calculatedVolunteerHours: number
  averageHoursPerVolunteer: number
}

export type ImpactAnalyticsData = {
  filters: ImpactDashboardFilters
  overview: ImpactDashboardOverview
  monthlyTrend: ImpactMonthlyTrend[]
  events: ImpactEventPerformance[]
  categorySummary: ImpactCategorySummary[]
  sdgSummary: ImpactSdgSummary[]
  departmentContribution: ImpactDepartmentContribution[]
  volunteerContribution: ImpactVolunteerContribution
  availableYears: number[]
  categories: Array<{ id: string; name: string }>
}

export type ImpactEventDetail = {
  event: { id: string; name: string; date: string; location: string; eventStatus: string }
  impact: {
    id: string; status: string; volunteers: number; volunteerHours: number; participants: number
    beneficiaries: number; directBeneficiaries: number; indirectBeneficiaries: number
    budgetUsed: number; donationAmount: number; summary: string | null
    successNotes: string | null; challenges: string | null; verifiedAt: string | null
    publishedAt: string | null; updatedAt: string
  }
  categories: Array<{ id: string; name: string }>
  sdgs: Array<{ id: string; goalNumber: number; name: string }>
  departmentContribution: Array<{
    departmentId: string; departmentName: string; volunteerCount: number
    attendanceHours: number; dutyHours: number; volunteerHours: number; completedTasks: number
  }>
}

