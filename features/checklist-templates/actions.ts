'use server'

import type { AdminActionState } from '@/features/admin/types'
import { safeActionError, successAction } from '@/features/admin/actions/actionUtils'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { createTemplateSchema, duplicateTemplateSchema, templateIdSchema, templateItemSchema, updateTemplateSchema } from './schemas'

const paths = (id?: string) => ['/admin/checklist-templates', ...(id ? [`/admin/checklist-templates/${id}`] : [])]

export async function createChecklistTemplateAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = createTemplateSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the template fields.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('create_event_checklist_template' as never, {
    p_event_type: parsed.data.eventType,
    p_title: parsed.data.title,
    p_description: parsed.data.description || null,
  } as never)
  if (error) return safeActionError()
  return successAction(paths())
}

export async function updateChecklistTemplateAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = updateTemplateSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the template fields.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('update_event_checklist_template' as never, {
    p_template_id: parsed.data.id,
    p_title: parsed.data.title,
    p_description: parsed.data.description || '',
  } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.id))
}

export async function duplicateChecklistTemplateAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = duplicateTemplateSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the duplicate template fields.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('duplicate_event_checklist_template' as never, {
    p_template_id: parsed.data.id,
    p_event_type: parsed.data.eventType,
    p_title: parsed.data.title,
  } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.id))
}

export async function archiveChecklistTemplateAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = templateIdSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to identify the template.' }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('archive_event_checklist_template' as never, { p_template_id: parsed.data.id } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.data.id))
}

export async function addChecklistTemplateItemAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = templateItemSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the template task fields.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('add_event_checklist_template_item' as never, {
    p_template_id: parsed.data.templateId,
    p_task_title: parsed.data.taskTitle,
    p_task_description: parsed.data.taskDescription || '',
    p_department_id: parsed.data.departmentId,
    p_priority: parsed.data.priority,
    p_default_deadline_days: parsed.data.defaultDeadlineDays,
    p_is_required: parsed.data.isRequired,
  } as never)
  if (error || !data) return safeActionError()
  const { error: weightError } = await supabase.rpc('set_event_checklist_template_item_weight' as never, {
    p_item_id: String(data),
    p_importance_level: parsed.data.importanceLevel,
    p_performance_weight: parsed.data.performanceWeight,
  } as never)
  if (weightError) return safeActionError()
  return successAction(paths(parsed.data.templateId))
}

export async function updateChecklistTemplateItemAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = templateItemSchema.required({ id: true }).safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Please review the template task fields.', fieldErrors: parsed.error.flatten().fieldErrors }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('update_event_checklist_template_item' as never, {
    p_item_id: parsed.data.id,
    p_task_title: parsed.data.taskTitle,
    p_task_description: parsed.data.taskDescription || '',
    p_department_id: parsed.data.departmentId,
    p_priority: parsed.data.priority,
    p_default_deadline_days: parsed.data.defaultDeadlineDays,
    p_is_required: parsed.data.isRequired,
  } as never)
  if (error) return safeActionError()
  const { error: weightError } = await supabase.rpc('set_event_checklist_template_item_weight' as never, {
    p_item_id: parsed.data.id,
    p_importance_level: parsed.data.importanceLevel,
    p_performance_weight: parsed.data.performanceWeight,
  } as never)
  if (weightError) return safeActionError()
  return successAction(paths(parsed.data.templateId))
}
export async function removeChecklistTemplateItemAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = zodItemId(formData)
  if (!parsed) return { status: 'error', message: 'Unable to identify the template task.' }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('remove_event_checklist_template_item' as never, { p_item_id: parsed.id } as never)
  if (error) return safeActionError()
  return successAction(paths(parsed.templateId))
}

function zodItemId(formData: FormData){
  const id = String(formData.get('id') ?? '')
  const templateId = String(formData.get('templateId') ?? '')
  const parsed = templateIdSchema.safeParse({ id })
  const template = templateIdSchema.safeParse({ id: templateId })
  return parsed.success && template.success ? { id: parsed.data.id, templateId: template.data.id } : null
}
