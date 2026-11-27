export type EventChecklistStatus = 'draft' | 'published' | 'completed' | 'archived'
export type EventChecklistTaskStatus = 'pending' | 'assigned' | 'in_progress' | 'submitted' | 'under_review' | 'approved' | 'revision_required'
export type EventChecklistPriority = 'low' | 'normal' | 'high' | 'urgent'

export type EventChecklistTask = {
  id: string
  serialNumber: number
  taskTitle: string
  taskDescription: string
  departmentId: string
  departmentName: string
  priority: EventChecklistPriority
  importanceLevel: 'low' | 'medium' | 'high' | 'critical'
  performanceWeight: number
  dueAt: string | null
  isRequired: boolean
  status: EventChecklistTaskStatus
  assignedToProfileId: string | null
  assignedToName: string | null
  eventTaskId: string | null
  completedAt: string | null
  approvedAt: string | null
  delaySeconds: number | null
  isDelayed: boolean
  responsibilityStatus: 'pending' | 'accepted' | 'modification_requested' | null
  canUpdate: boolean
}

export type EventChecklist = {
  instanceId: string
  eventId: string
  eventTitle: string
  eventDate: string
  location: string
  checklistStatus: EventChecklistStatus
  publishedAt: string | null
  canManage: boolean
  canReview: boolean
  isPanelViewer: boolean
  taskCount: number
  approvedCount: number
  progressPercent: number
  tasks: EventChecklistTask[]
}

export type EventChecklistSummary = {
  instanceId: string
  eventId: string
  eventTitle: string
  eventDate: string
  location: string
  status: EventChecklistStatus
  taskCount: number
  approvedCount: number
  submittedCount: number
  progressPercent: number
}
