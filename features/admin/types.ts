import type { StaffAccessContext } from '@/features/staff/types'

export type AdminPermissions = {
  canReviewMembershipApplications: boolean
  canReviewPanelApprovals: boolean
  canManageVolunteers: boolean
  canManageDepartments: boolean
  canManagePlatformRoles: boolean
  canViewAuditLogs: boolean
  canViewAccessControl: boolean
  canManageAccessGrants: boolean
  canReviewApprovalRequests: boolean
  canCreateStaffInvitations: boolean
  canManageEvents: boolean
  canManageChecklists: boolean
  canViewBloodAdmin: boolean
  canViewCommittees: boolean
  canManageCommittees: boolean
  canViewPerformance: boolean
  canReviewPerformance: boolean
  canManagePerformance: boolean
  canViewImpact: boolean
  canManageImpact: boolean
  canVerifyImpact: boolean
}

export type AdminContext = {
  staff: StaffAccessContext
  permissions: AdminPermissions
  isAdmin: boolean
}

export type AdminListParams = {
  page: number
  pageSize: number
  search?: string
  status?: string
}

export type AdminActionState = {
  status: 'idle' | 'success' | 'error'
  message?: string
  fieldErrors?: Record<string, string[]>
}

export const initialAdminActionState: AdminActionState = {
  status: 'idle',
}


