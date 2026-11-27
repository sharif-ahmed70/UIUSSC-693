'use server'

import type { AdminActionState } from '@/features/admin/types'
import { safeActionError, successAction } from '@/features/admin/actions/actionUtils'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { beginReviewSchema, taskUpdateSchema } from './schemas'

export async function beginTaskReviewAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const parsed = beginReviewSchema.safeParse(Object.fromEntries(formData))
  if (!parsed.success) return { status: 'error', message: 'Unable to identify the submission.' }
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('begin_event_task_review' as never, { p_submission_id: parsed.data.id } as never)
  if (error) return safeActionError()
  return successAction(['/staff/tasks', '/admin/events', '/staff/checklists'])
}

export async function addTaskUpdateAction(_state: AdminActionState, formData: FormData): Promise<AdminActionState>{
  const evidenceTypes = formData.getAll('evidenceType').map(String).filter(Boolean)
  const evidenceLabels = formData.getAll('evidenceLabel').map(String).filter(Boolean)
  const evidenceUrls = formData.getAll('evidenceUrl').map(String).filter(Boolean)
  const parsed = taskUpdateSchema.safeParse({
    id: formData.get('id'),
    updateNote: formData.get('updateNote'),
    progressPercent: formData.get('progressPercent') || undefined,
    evidenceTypes,
    evidenceLabels,
    evidenceUrls,
  })
  if (!parsed.success) return { status: 'error', message: 'Please review the update and evidence fields.', fieldErrors: parsed.error.flatten().fieldErrors }
  const evidence = parsed.data.evidenceUrls.map((url, index) => ({
    evidenceType: parsed.data.evidenceTypes[index],
    label: parsed.data.evidenceLabels[index],
    url,
  }))
  const supabase = await createServerSupabaseClient()
  const { error } = await supabase.rpc('add_event_task_update' as never, {
    p_task_id: parsed.data.id,
    p_update_note: parsed.data.updateNote,
    p_progress_percent: parsed.data.progressPercent ?? null,
    p_evidence_links: evidence,
  } as never)
  if (error) return safeActionError()
  return successAction([`/staff/tasks/${parsed.data.id}`, '/staff/tasks', '/staff/checklists'])
}
