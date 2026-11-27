import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { ChecklistTemplate, ChecklistTemplateSummary } from './types'

export async function getChecklistTemplates(): Promise<ChecklistTemplateSummary[]>{
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('list_event_checklist_templates' as never)
  if (error || !data) return []
  return data as unknown as ChecklistTemplateSummary[]
}

export async function getChecklistTemplate(templateId: string): Promise<ChecklistTemplate | null>{
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('get_event_checklist_template' as never, { p_template_id: templateId } as never)
  if (error || !data) return null
  return data as unknown as ChecklistTemplate
}
