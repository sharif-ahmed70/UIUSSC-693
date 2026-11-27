export type ResponsibilityStatus = 'pending' | 'accepted' | 'modification_requested'

export type DepartmentResponsibilitySummary = {
  assignmentId: string
  departmentId: string
  departmentName: string
  status: ResponsibilityStatus
  acceptedByName: string | null
  acceptedAt: string | null
  modificationReason: string | null
  canAccept: boolean
  canManage: boolean
  totalTasks: number
  approvedTasks: number
  pendingTasks: number
  delayedTasks: number
  revisionRequiredTasks: number
  totalWeight: number
  approvedWeight: number
  completionPercent: number
  weightedCompletionPercent: number
}
