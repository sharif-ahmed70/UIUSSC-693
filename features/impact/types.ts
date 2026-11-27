export type ImpactStatus =
  | 'draft'
  | 'submitted'
  | 'under_review'
  | 'verified'
  | 'published'
  | 'rejected'
  | 'correction_required'

export type ImpactOption = {
  id: string
  name: string
}

export type ImpactEventOption = {
  id: string
  title: string
  eventDate: string
}

export type ImpactRecord = {
  id: string
  eventId: string
  eventTitle: string
  eventDate: string
  status: ImpactStatus
  participantCount: number
  volunteerCount: number
  volunteerHours: number
  beneficiaryCount: number
  directBeneficiaryCount: number
  indirectBeneficiaryCount: number
  budgetUsed: number
  donationAmount: number
  impactSummary: string | null
  successNotes: string | null
  challenges: string | null
  rejectionReason: string | null
  categoryIds: string[]
  sdgIds: string[]
  updatedAt: string
}

export type ImpactManagementData = {
  canManage: boolean
  canVerify: boolean
  eventsNeedingImpact: ImpactEventOption[]
  events: ImpactEventOption[]
  categories: ImpactOption[]
  sdgs: Array<ImpactOption & { goalNumber: number }>
  records: ImpactRecord[]
}

export type ImpactActionState = {
  status: 'idle' | 'success' | 'error'
  message?: string
}


export type ImpactQualityDashboard = {
  year: number
  canManage: boolean
  canVerify: boolean
  period: {
    id: string | null
    status: 'draft' | 'reviewed' | 'finalized'
    reviewedAt: string | null
    finalizedAt: string | null
  }
  overview: {
    totalEvents: number
    completeImpactRecords: number
    pendingVerification: number
    missingImpactRecords: number
    correctionRequests: number
    dataCompletionPercentage: number
    readinessPercentage: number
    pendingCorrections: number
  }
  missingEvents: Array<{
    eventId: string
    eventName: string
    eventDate: string
    responsibleDepartment: string
  }>
  verificationQueue: Array<{
    impactRecordId: string
    eventId: string
    eventName: string
    eventDate: string
    submittedBy: string | null
    submittedAt: string | null
    status: ImpactStatus
    completenessScore: number
    requiredComplete: boolean
  }>
  correctionRequests: Array<{
    id: string
    impactRecordId: string
    eventId: string
    eventName: string
    requestedBy: string
    reason: string
    status: 'pending' | 'approved' | 'rejected'
    createdAt: string
    reviewedBy: string | null
    reviewedAt: string | null
    reviewReason: string | null
  }>
  issues: {
    missingImpactRecords: number
    unverifiedRecords: number
    pendingCorrections: number
  }
}
