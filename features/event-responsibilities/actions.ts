'use server'

import type { AdminActionState } from '@/features/admin/types'
import { safeActionError, successAction } from '@/features/admin/actions/actionUtils'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { checklistWeightSchema, modificationRequestSchema, reopenResponsibilitySchema, responsibilityIdSchema } from './schemas'

function paths(eventId: string, operationId?: string){
  return [
    '/staff/checklists',
    `/staff/checklists/${eventId}`,
    '/staff/tasks',
    '/notifications',
    ...(operationId ? [`/admin/events/${operationId}`, `/admin/events/${operationId}/checklist`] : []),
  ]
}

export async function acceptChecklistResponsibilityAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = responsibilityIdSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to identify the department responsibility.' }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('accept_event_checklist_responsibility' as never, { p_assignment_id: parsed.data.id } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.eventId, parsed.data.operationId))
}

export async function requestChecklistModificationAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = modificationRequestSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'A clear modification reason is required.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('request_event_checklist_responsibility_modification' as never, {
    p_assignment_id: parsed.data.id,
    p_reason: parsed.data.reason,
  } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.eventId, parsed.data.operationId))
}

export async function reopenChecklistResponsibilityAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = reopenResponsibilitySchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to reopen the department responsibility.' }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('reopen_event_checklist_responsibility' as never, {
    p_assignment_id: parsed.data.id,
    p_note: parsed.data.note || null,
  } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.eventId, parsed.data.operationId))
}

export async function setChecklistTaskWeightAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = checklistWeightSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the importance and weight.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('set_event_checklist_task_weight' as never, {
    p_assignment_id: parsed.data.id,
    p_importance_level: parsed.data.importanceLevel,
    p_performance_weight: parsed.data.performanceWeight,
  } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.eventId, parsed.data.operationId))
}
