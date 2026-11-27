import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { ChecklistProgress, MyTaskPerformance, TaskUpdate } from './types'

export async function refreshChecklistDelays(){
  const supabase = await createServerSupabaseClient()
  await supabase.rpc('refresh_event_checklist_delays' as never)
}

export async function getChecklistProgress(eventId: string): Promise<ChecklistProgress | null>{
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('get_event_checklist_progress' as never, { p_event_id: eventId } as never)
  if (error || !data) return null
  return data as unknown as ChecklistProgress
}

export async function getMyTaskPerformance(): Promise<MyTaskPerformance | null>{
  const supabase = await createServerSupabaseClient()
  const { data, error } = await supabase.rpc('get_my_event_task_performance' as never)
  if (error || !data) return null
  return data as unknown as MyTaskPerformance
}

export async function getTaskUpdates(taskId: string): Promise<TaskUpdate[]>{
  await refreshChecklistDelays()
  const supabase = await createServerSupabaseClient()
  const { data: updates } = await supabase
    .from('event_task_updates' as never)
    .select('id,task_id,created_by,update_note,progress_percent,created_at,volunteer_profiles!event_task_updates_created_by_fkey(full_name)' as never)
    .eq('task_id' as never, taskId)
    .order('created_at' as never, { ascending: false })

  const rows = (updates ?? []) as unknown as Array<{
    id: string; task_id: string; created_by: string; update_note: string; progress_percent: number | null; created_at: string
    volunteer_profiles: { full_name: string | null } | null
  }>
  const ids = rows.map((row) => row.id)
  const { data: evidence } = ids.length
    ? await supabase
        .from('event_task_update_evidence_links' as never)
        .select('id,task_update_id,evidence_type,label,url' as never)
        .in('task_update_id' as never, ids)
    : { data: [] }
  const byUpdate = new Map<string, TaskUpdate['evidenceLinks']>()
  ;((evidence ?? []) as unknown as Array<{ id: string; task_update_id: string; evidence_type: string; label: string; url: string }>).forEach((item) => {
    byUpdate.set(item.task_update_id, [...(byUpdate.get(item.task_update_id) ?? []), {
      id: item.id, evidenceType: item.evidence_type, label: item.label, url: item.url,
    }])
  })
  return rows.map((row) => ({
    id: row.id,
    taskId: row.task_id,
    createdBy: row.created_by,
    creatorName: row.volunteer_profiles?.full_name ?? 'Member',
    updateNote: row.update_note,
    progressPercent: row.progress_percent,
    createdAt: row.created_at,
    evidenceLinks: byUpdate.get(row.id) ?? [],
  }))
}

export async function getCanReviewTask(taskId: string): Promise<boolean>{
  const supabase = await createServerSupabaseClient()
  const { data } = await supabase.rpc('can_review_event_task' as never, { p_task_id: taskId } as never)
  return Boolean(data)
}