export type PanelApprovalRequest = {
  applicationId: string
  applicantName: string
  officialEmail: string
  studentId: string
  requestedPositionId: string
  requestedPositionName: string
  requestedDepartmentId: string | null
  requestedDepartmentName: string | null
  emailVerified: boolean
  phoneVerified: boolean
  verificationStatus: string
  requestStatus: string
  requestedAt: string
  volunteerProfileId: string
}
