import 'server-only'

import { getStaffAccessContext } from '@/features/staff/queries/getStaffAccessContext'
import type { AdminContext } from '@/features/admin/types'
import { createServerSupabaseClient } from '@/lib/supabase/server'

export async function getAdminContext(): Promise<AdminContext>{
  const staff = await getStaffAccessContext()

  if (!staff.userId || !staff.profile || staff.profile.accountStatus !== 'approved' || staff.profile.onboardingStatus !== 'approved') {
    return {
      staff,
      permissions: {
        canReviewMembershipApplications: false,
        canReviewPanelApprovals: false,
        canManageVolunteers: false,
        canManageDepartments: false,
        canManagePlatformRoles: false,
        canViewAuditLogs: false,
        canViewAccessControl: false,
        canManageAccessGrants: false,
        canReviewApprovalRequests: false,
        canCreateStaffInvitations: false,
        canManageEvents: false,
        canManageChecklists: false,
        canViewBloodAdmin: false,
        canViewCommittees: false,
        canManageCommittees: false,
        canViewPerformance: false,
        canReviewPerformance: false,
        canManagePerformance: false,
        canViewImpact: false,
        canManageImpact: false,
        canVerifyImpact: false,
      },
      isAdmin: false,
    }
  }

  const supabase = await createServerSupabaseClient()
  const [
    reviewApplications,
    reviewPanelApprovals,
    manageVolunteers,
    manageDepartments,
    managePlatformRoles,
    viewAuditLogs,
    viewAccessControl,
    manageAccessGrants,
    reviewApprovalRequests,
    createStaffInvitations,
    manageEvents,
    manageChecklists,
    viewCommittees,
    manageCommittees,
    viewPerformance,
    reviewPerformance,
    managePerformance,
    viewImpact,
    manageImpact,
    verifyImpact,
  ] = await Promise.all([
    supabase.rpc('can_review_membership_applications'),
    supabase.rpc('can_review_panel_approvals' as never),
    supabase.rpc('can_manage_volunteers'),
    supabase.rpc('can_manage_departments'),
    supabase.rpc('can_manage_platform_roles'),
    supabase.rpc('can_view_audit_logs'),
    supabase.rpc('has_effective_permission', { permission_key: 'access_grants.view', scope_type: 'global' }),
    supabase.rpc('has_effective_permission', { permission_key: 'access_grants.manage', scope_type: 'global' }),
    supabase.rpc('has_effective_permission', { permission_key: 'approval_requests.review', scope_type: 'global' }),
    supabase.rpc('has_effective_permission', { permission_key: 'staff_invitations.create', scope_type: 'global' }),
    supabase.rpc('has_effective_permission', { permission_key: 'events.view_internal', scope_type: 'global' }),
    supabase.rpc('has_effective_permission', { permission_key: 'event.checklist.manage', scope_type: 'global' }),
    supabase.rpc('can_view_committees' as never),
    supabase.rpc('can_manage_committees' as never),
    supabase.rpc('can_access_performance' as never, { p_permission_key: 'performance.view' } as never),
    supabase.rpc('can_access_performance' as never, { p_permission_key: 'performance.review' } as never),
    supabase.rpc('can_access_performance' as never, { p_permission_key: 'performance.manage' } as never),
    supabase.rpc('can_access_impact' as never, { p_permission_key: 'impact.view', p_event_id: null } as never),
    supabase.rpc('can_access_impact' as never, { p_permission_key: 'impact.manage', p_event_id: null } as never),
    supabase.rpc('can_access_impact' as never, { p_permission_key: 'impact.verify', p_event_id: null } as never),
  ])

  const permissions = {
    canReviewMembershipApplications: Boolean(reviewApplications.data),
    canReviewPanelApprovals: Boolean(reviewPanelApprovals.data),
    canManageVolunteers: Boolean(manageVolunteers.data),
    canManageDepartments: Boolean(manageDepartments.data),
    canManagePlatformRoles: Boolean(managePlatformRoles.data),
    canViewAuditLogs: Boolean(viewAuditLogs.data),
    canViewAccessControl: Boolean(viewAccessControl.data),
    canManageAccessGrants: Boolean(manageAccessGrants.data),
    canReviewApprovalRequests: Boolean(reviewApprovalRequests.data),
    canCreateStaffInvitations: Boolean(createStaffInvitations.data),
    canManageEvents: Boolean(manageEvents.data),
    canManageChecklists: Boolean(manageChecklists.data),
    canViewBloodAdmin: staff.platformRoles.includes('super_admin'),
    canViewCommittees: Boolean(viewCommittees.data),
    canManageCommittees: Boolean(manageCommittees.data),
    canViewPerformance: Boolean(viewPerformance.data),
    canReviewPerformance: Boolean(reviewPerformance.data),
    canManagePerformance: Boolean(managePerformance.data),
    canViewImpact: Boolean(viewImpact.data),
    canManageImpact: Boolean(manageImpact.data),
    canVerifyImpact: Boolean(verifyImpact.data),
  }

  return {
    staff,
    permissions,
    isAdmin: Object.values(permissions).some(Boolean),
  }
}


