'use server'

import { revalidatePath } from 'next/cache'
import { z } from 'zod'
import { createServerSupabaseClient } from '@/lib/supabase/server'

type RpcClient = { rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ error: { message?: string } | null }> }

export async function reviewKpiCorrectionRequestAction(formData: FormData) {
  const parsed = z.object({
    profileId: z.uuid(), requestId: z.uuid(), status: z.enum(['approved', 'rejected', 'closed']),
    reason: z.string().trim().min(3).max(2000),
  }).safeParse({ profileId: formData.get('profileId'), requestId: formData.get('requestId'), status: formData.get('status'), reason: formData.get('reason') })
  if (!parsed.success) return
  const supabase = await createServerSupabaseClient()
  const { error } = await (supabase as unknown as RpcClient).rpc('review_kpi_correction_request', {
    p_request_id: parsed.data.requestId, p_status: parsed.data.status, p_reason: parsed.data.reason,
  })
  if (error) throw new Error(error.message || 'Correction review failed')
  revalidatePath('/admin/performance')
  revalidatePath(`/admin/performance/member/${parsed.data.profileId}`)
}
