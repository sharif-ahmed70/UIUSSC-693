'use server'

import { revalidatePath } from 'next/cache'
import type { AdminActionState } from '@/features/admin/types'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import { toDhakaIsoDateTime } from '@/lib/date'
import { assignEventVolunteerSchema, changeEventVolunteerStatusSchema } from './schemas'

type EventDutyActionRpc = {
  rpc(name: 'assign_event_volunteer', args: Record<string, unknown>): PromiseLike<{ error: { code?: string; message: string } | null }>
  rpc(name: 'change_event_volunteer_assignment_status', args: Record<string, unknown>): PromiseLike<{ error: { code?: string; message: string } | null }>
}

export async function assignEventVolunteerAction(
  _state: AdminActionState,
  formData: FormData,
): Promise<AdminActionState> {
  const parsed = assignEventVolunteerSchema.safeParse(Object.fromEntries(formData))
  if(!parsed.success){
    return { status: 'error', message: 'Please review the duty details.', fieldErrors: parsed.error.flatten().fieldErrors }
  }

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as EventDutyActionRpc
  const { error } = await rpc.rpc('assign_event_volunteer', {
    p_event_id: parsed.data.eventId,
    p_department_id: parsed.data.departmentId,
    p_volunteer_profile_id: parsed.data.volunteerProfileId,
    p_duty_title: parsed.data.dutyTitle,
    p_assignment_type: parsed.data.assignmentType,
    p_location: parsed.data.location ?? null,
    p_start_time: parsed.data.startTime ? toDhakaIsoDateTime(parsed.data.startTime) : null,
    p_end_time: parsed.data.endTime ? toDhakaIsoDateTime(parsed.data.endTime) : null,
  })

  if(error){
    if(error.code === '23505' || error.message.includes('already exists')){
      return { status: 'error', message: 'This volunteer already has the same active duty.' }
    }
    if(error.code === '42501') return { status: 'error', message: 'You are not authorized to manage this event department.' }
    return { status: 'error', message: 'The event duty could not be assigned.' }
  }

  revalidateDutyPaths()
  return { status: 'success', message: 'Event duty assigned and the volunteer was notified.' }
}

export async function changeEventVolunteerStatusAction(
  _state: AdminActionState,
  formData: FormData,
): Promise<AdminActionState> {
  const parsed = changeEventVolunteerStatusSchema.safeParse(Object.fromEntries(formData))
  if(!parsed.success){
    return { status: 'error', message: parsed.error.issues[0]?.message ?? 'Please review the status change.' }
  }

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as EventDutyActionRpc
  const { error } = await rpc.rpc('change_event_volunteer_assignment_status', {
    p_assignment_id: parsed.data.id,
    p_status: parsed.data.status,
    p_reason: parsed.data.reason ?? null,
  })

  if(error){
    if(error.code === '42501') return { status: 'error', message: 'You are not authorized to update this duty.' }
    return { status: 'error', message: 'The event duty status could not be updated.' }
  }

  revalidateDutyPaths()
  return { status: 'success', message: 'Event duty status updated.' }
}

function revalidateDutyPaths(){
  revalidatePath('/staff/event-duties')
  revalidatePath('/member/dashboard')
  revalidatePath('/notifications')
  revalidatePath('/staff/volunteer/dashboard')
}
