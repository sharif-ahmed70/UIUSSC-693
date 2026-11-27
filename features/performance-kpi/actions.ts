'use server'

import { revalidatePath } from 'next/cache'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { calculateKpiSchema, createKpiPeriodSchema } from './schemas'

type RpcClient = {
  rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ data: unknown; error: { message?: string } | null }>
}

function text(formData: FormData, key: string){
  const value = formData.get(key)
  return typeof value === 'string' ? value : ''
}

export async function createKpiPeriodAction(formData: FormData){
  const parsed = createKpiPeriodSchema.safeParse({
    name: text(formData, 'name'),
    startDate: text(formData, 'startDate'),
    endDate: text(formData, 'endDate'),
  })
  if(!parsed.success) return

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { error } = await rpc.rpc('create_kpi_evaluation_period', {
    p_name: parsed.data.name,
    p_start_date: parsed.data.startDate,
    p_end_date: parsed.data.endDate,
  })
  if(error) console.error('[performance-kpi] period creation failed')
  revalidatePath('/admin/performance')
}

export async function calculateMemberKpiAction(formData: FormData){
  const parsed = calculateKpiSchema.safeParse({
    profileId: text(formData, 'profileId'),
    periodId: text(formData, 'periodId'),
  })
  if(!parsed.success) return

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { error } = await rpc.rpc('calculate_member_kpi', {
    p_profile_id: parsed.data.profileId,
    p_period_id: parsed.data.periodId,
  })
  if(error) console.error('[performance-kpi] calculation failed')
  revalidatePath('/admin/performance')
}
