export type ChecklistTemplateSummary = {
  id: string
  eventType: string
  title: string
  description: string | null
  status: 'active' | 'archived'
  taskCount: number
  updatedAt: string
}

export type ChecklistTemplateItem = {
  id: string
  serialNumber: number
  taskTitle: string
  taskDescription: string | null
  departmentId: string
  departmentName: string
  priority: 'low' | 'normal' | 'high' | 'urgent'
  importanceLevel: 'low' | 'medium' | 'high' | 'critical'
  performanceWeight: number
  defaultDeadlineDays: number
  isRequired: boolean
}

export type ChecklistTemplate = ChecklistTemplateSummary & {
  sourceTemplateId: string | null
  items: ChecklistTemplateItem[]
}
