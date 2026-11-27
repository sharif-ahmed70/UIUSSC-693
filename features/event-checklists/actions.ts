'use server'

import type { AdminActionState } from '@/features/admin/types'
import { safeActionError, successAction } from '@/features/admin/actions/actionUtils'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { checklistTaskIdSchema, checklistTaskSchema, loadChecklistSchema, publishChecklistSchema } from './schemas'

function checklistPaths(eventId: string, operationId: string){
  return [
    `/admin/events/${operationId}`,
    `/admin/events/${operationId}/checklist`,
    '/admin/events',
    '/staff/checklists',
    `/staff/checklists/${eventId}`,
    '/staff/tasks',
    '/notifications',
  ]
}

export async function loadEventChecklistAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = loadChecklistSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to identify the event checklist template.' }

  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('load_event_checklist_template' as never, {
    p_event_id: parsed.data.eventId,
    p_event_type: parsed.data.eventType,
  } as never)
  if (error) return safeActionError()
  return successAction(checklistPaths(parsed.data.eventId, parsed.data.operationId))
}

export async function addEventChecklistTaskAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = checklistTaskSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the checklist task fields.', fieldErrors: parsed.error.flatten().fieldErrors }

  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('add_event_checklist_task' as never, {
    p_event_id: parsed.data.eventId,
    p_task_title: parsed.data.taskTitle,
    p_task_description: parsed.data.taskDescription,
    p_department_id: parsed.data.departmentId,
    p_priority: parsed.data.priority,
    p_due_at: parsed.data.dueAt,
    p_assigned_to_profile_id: parsed.data.assignedToProfileId,
    p_is_required: parsed.data.isRequired,
  } as never)
  if (error) return safeActionError()
  return successAction(checklistPaths(parsed.data.eventId, parsed.data.operationId))
}

export async function updateEventChecklistTaskAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = checklistTaskSchema.required({ id: true }).safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the checklist task fields.', fieldErrors: parsed.error.flatten().fieldErrors }

  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('update_event_checklist_task' as never, {
    p_assignment_id: parsed.data.id,
    p_task_title: parsed.data.taskTitle,
    p_task_description: parsed.data.taskDescription,
    p_department_id: parsed.data.departmentId,
    p_priority: parsed.data.priority,
    p_due_at: parsed.data.dueAt,
    p_assigned_to_profile_id: parsed.data.assignedToProfileId,
    p_is_required: parsed.data.isRequired,
  } as never)
  if (error) return safeActionError()
  return successAction(checklistPaths(parsed.data.eventId, parsed.data.operationId))
}

export async function removeEventChecklistTaskAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = checklistTaskIdSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to identify the checklist task.' }

  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('remove_event_checklist_task' as never, { p_assignment_id: parsed.data.id } as never)
  if (error) return safeActionError()
  return successAction(checklistPaths(parsed.data.eventId, parsed.data.operationId))
}

export async function publishEventChecklistAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = publishChecklistSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to identify the event checklist.' }

  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('publish_event_checklist' as never, { p_event_id: parsed.data.eventId } as never)
  if (error) return safeActionError()
  return successAction(checklistPaths(parsed.data.eventId, parsed.data.operationId))
}
