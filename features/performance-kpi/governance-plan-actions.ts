'use server'

import { revalidatePath } from 'next/cache'
import { z } from 'zod'
import { createServerSupabaseClient } from '@/lib/supabase/server'

type RpcClient = { rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ error: { message?: string } | null }> }

export async function updateGovernanceImprovementPlanStatusAction(formData: FormData) {
  const parsed = z.object({ profileId: z.uuid(), planId: z.uuid(), status: z.enum(['active', 'completed', 'failed', 'closed']) }).safeParse({
    profileId: formData.get('profileId'), planId: formData.get('planId'), status: formData.get('status'),
  })
  if (!parsed.success) return
  const supabase = await createServerSupabaseClient()
  const { error } = await (supabase as unknown as RpcClient).rpc('update_improvement_plan_status', {
    p_plan_id: parsed.data.planId, p_status: parsed.data.status,
  })
  if (error) throw new Error(error.message || 'Improvement plan update failed')
  revalidatePath('/admin/performance')
  revalidatePath(`/admin/performance/member/${parsed.data.profileId}`)
}
