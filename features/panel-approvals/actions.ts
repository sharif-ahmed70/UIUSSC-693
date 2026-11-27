'use server'

import type { AdminActionState } from '@/features/admin/types'
import { requireAdminAction, safeActionError, successAction } from '@/features/admin/actions/actionUtils'
import { panelApprovalReviewSchema } from './schemas'

type PanelApprovalRpcClient = {
  rpc: (
    name: 'review_panel_member_registration',
    args: { p_application_id: string; p_decision: 'approved' | 'rejected'; p_reason: string | null },
  ) => PromiseLike<{ error: { message: string } | null }>
}

export async function reviewPanelApprovalAction(
  _state: AdminActionState,
  formData: FormData,
): Promise<AdminActionState> {
  const parsed = panelApprovalReviewSchema.safeParse({
    applicationId: formData.get('id'),
    decision: formData.get('decision'),
    reason: formData.get('reason') || undefined,
  })

  if(!parsed.success){
    return {
      status: 'error',
      message: 'Review the decision details.',
      fieldErrors: parsed.error.flatten().fieldErrors,
    }
  }

  const admin = await requireAdminAction('canReviewPanelApprovals')
  if('error' in admin) return admin.error

  const rpc = admin.supabase as unknown as PanelApprovalRpcClient
  const { error } = await rpc.rpc('review_panel_member_registration', {
    p_application_id: parsed.data.applicationId,
    p_decision: parsed.data.decision,
    p_reason: parsed.data.reason ?? null,
  })

  if(error){
    console.warn('Panel approval review failed', { message: error.message })
    return safeActionError()
  }

  return successAction([
    '/admin',
    '/admin/panel-approvals',
    '/admin/volunteers',
    '/staff',
  ])
}
