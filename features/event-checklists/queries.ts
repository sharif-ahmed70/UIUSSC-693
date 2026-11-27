import 'server-only'

import { refreshChecklistDelays } from '@/features/event-execution/queries'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { EventChecklist, EventChecklistSummary } from './types'

export async function getEventChecklist(eventId: string): Promise<EventChecklist | null>{
  await refreshChecklistDelays()
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('get_event_checklist' as never, { p_event_id: eventId } as never)
  if (error || !data) return null
  return data as unknown as EventChecklist
}

export async function getEventChecklistSummaries(): Promise<EventChecklistSummary[]>{
  await refreshChecklistDelays()
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('list_event_checklists' as never)
  if (error || !data) return []
  return data as unknown as EventChecklistSummary[]
}
