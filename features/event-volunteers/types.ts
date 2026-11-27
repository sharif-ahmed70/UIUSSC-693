export type EventDutyStatus = 'assigned' | 'confirmed' | 'completed' | 'cancelled'

export type EventDuty = {
  assignmentId: string
  eventId: string
  eventName: string
  eventDate: string
  departmentId: string
  departmentName: string
  dutyTitle: string
  assignmentType: string
  location: string | null
  startTime: string | null
  endTime: string | null
  status: EventDutyStatus
  createdAt: string
}

export type ManagedEventDuty = EventDuty & {
  volunteerProfileId: string
  volunteerName: string
  studentId: string | null
}

export type EventDutyScope = {
  eventId: string
  eventName: string
  eventDate: string
  departmentId: string
  departmentName: string
}

export type EventDutyCandidate = {
  profileId: string
  fullName: string
  studentId: string | null
  memberCategory: string | null
}

export type EventDutyManagementData = {
  scopes: EventDutyScope[]
  selectedScope: EventDutyScope | null
  candidates: EventDutyCandidate[]
  assignments: ManagedEventDuty[]
  available: boolean
}

