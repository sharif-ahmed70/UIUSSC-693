import type { AdminPermissions } from '@/features/admin/types'

export function canAccessAdmin(permissions: AdminPermissions){
  return Object.values(permissions).some(Boolean)
}

export function adminNavigation(permissions: AdminPermissions){
  return [
    { href: '/admin', label: 'Dashboard', enabled: canAccessAdmin(permissions) },
    { href: '/admin/membership-applications', label: 'Applications', enabled: permissions.canReviewMembershipApplications },
    { href: '/admin/panel-approvals', label: 'Panel Approvals', enabled: permissions.canReviewPanelApprovals },
    { href: '/admin/volunteers', label: 'Volunteers', enabled: permissions.canManageVolunteers },
    { href: '/admin/department-memberships', label: 'Department Requests', enabled: permissions.canManageVolunteers },
    { href: '/admin/club-positions', label: 'Club Positions', enabled: permissions.canManageVolunteers },
    { href: '/admin/committees', label: 'Committees', enabled: permissions.canViewCommittees },
    { href: '/admin/events', label: 'Event Operations', enabled: permissions.canManageEvents },
    { href: '/admin/checklist-templates', label: 'Checklist Templates', enabled: permissions.canManageChecklists },
    { href: '/admin/event-progress', label: 'Event Progress', enabled: permissions.canManageEvents },
    { href: '/admin/performance', label: 'Performance', enabled: permissions.canViewPerformance },
    { href: '/admin/impact', label: 'Impact', enabled: permissions.canViewImpact },
    { href: '/admin/blood', label: 'Blood Reports', enabled: permissions.canViewBloodAdmin },
    { href: '/admin/departments', label: 'Departments', enabled: permissions.canManageDepartments },
    { href: '/admin/platform-roles', label: 'Platform Roles', enabled: permissions.canManagePlatformRoles },
    { href: '/admin/access-control', label: 'Access Control', enabled: permissions.canViewAccessControl },
    { href: '/admin/permissions', label: 'Permission Matrix', enabled: permissions.canViewAccessControl },
    { href: '/admin/access-review', label: 'Access Review', enabled: permissions.canViewAccessControl },
    { href: '/admin/approval-requests', label: 'Approval Requests', enabled: permissions.canReviewApprovalRequests },
    { href: '/admin/staff-invitations', label: 'Staff Invitations', enabled: permissions.canCreateStaffInvitations },
    { href: '/admin/audit-logs', label: 'Audit Logs', enabled: permissions.canViewAuditLogs },
  ].filter((item) => item.enabled)
}

