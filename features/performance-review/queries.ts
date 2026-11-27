import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { PositionReviewFoundation } from './types'

export async function getPositionReviewFoundation(profileId: string, fromDate: string, toDate: string, periodLabel?: string): Promise<PositionReviewFoundation | null>{
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('get_member_position_review_foundation' as never, {
    p_profile_id: profileId,
    p_from_date: fromDate,
    p_to_date: toDate,
    p_period_label: periodLabel || null,
  } as never)
  if (error || !data) return null
  return data as unknown as PositionReviewFoundation
}
