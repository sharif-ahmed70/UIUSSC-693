export type ChecklistDepartmentProgress = {
  departmentId: string
  departmentName: string
  totalTasks: number
  approvedTasks: number
  pendingTasks: number
  delayedTasks: number
  revisionRequiredTasks: number
  progressPercent: number
}

export type ChecklistProgress = {
  totalTasks: number
  approvedTasks: number
  pendingTasks: number
  delayedTasks: number
  revisionRequiredTasks: number
  progressPercent: number
  departments: ChecklistDepartmentProgress[]
}

export type MyTaskPerformance = {
  assignedTasks: number
  completedTasks: number
  lateTasks: number
  revisionRequiredTasks: number
  averageCompletionSeconds: number
  approvalRate: number
}

export type TaskUpdate = {
  id: string
  taskId: string
  createdBy: string
  creatorName: string
  updateNote: string
  progressPercent: number | null
  createdAt: string
  evidenceLinks: Array<{ id: string; evidenceType: string; label: string; url: string }>
}
