import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { DepartmentResponsibilitySummary } from './types'

export async function getEventResponsibilities(eventId: string): Promise<DepartmentResponsibilitySummary[]>{
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('get_event_checklist_responsibilities' as never, { p_event_id: eventId } as never)
  if (error || !data) return []
  return data as unknown as DepartmentResponsibilitySummary[]
}
