import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { PanelApprovalRequest } from './types'

type PanelApprovalRow = {
  application_id: string
  applicant_name: string
  official_email: string
  student_id: string
  requested_position_id: string
  requested_position_name: string
  requested_department_id: string | null
  requested_department_name: string | null
  email_verified: boolean
  phone_verified: boolean
  verification_status: string
  request_status: string
  requested_at: string
  volunteer_profile_id: string
}

type PanelApprovalRpcClient = {
  rpc: (
    name: 'list_panel_approval_requests',
    args: { p_status: string | null },
  ) => PromiseLike<{ data: PanelApprovalRow[] | null; error: { message: string } | null }>
}

export async function getPendingPanelApprovals(): Promise<PanelApprovalRequest[]> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as PanelApprovalRpcClient
  const { data, error } = await rpc.rpc('list_panel_approval_requests', {
    p_status: 'pending_panel_approval',
  })

  if(error){
    console.warn('Panel approval list unavailable', { message: error.message })
    return []
  }

  return (data ?? []).map((request) => ({
    applicationId: request.application_id,
    applicantName: request.applicant_name,
    officialEmail: request.official_email,
    studentId: request.student_id,
    requestedPositionId: request.requested_position_id,
    requestedPositionName: request.requested_position_name,
    requestedDepartmentId: request.requested_department_id,
    requestedDepartmentName: request.requested_department_name,
    emailVerified: request.email_verified,
    phoneVerified: request.phone_verified,
    verificationStatus: request.verification_status,
    requestStatus: request.request_status,
    requestedAt: request.requested_at,
    volunteerProfileId: request.volunteer_profile_id,
  }))
}
