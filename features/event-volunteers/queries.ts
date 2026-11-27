import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type {
  EventDuty,
  EventDutyCandidate,
  EventDutyManagementData,
  EventDutyScope,
  EventDutyStatus,
  ManagedEventDuty,
} from './types'

type RpcError = { code?: string; message?: string }
type RpcResult<T> = PromiseLike<{ data: T[] | null; error: RpcError | null }>

type EventDutyRpcClient = {
  rpc(name: 'get_my_event_duties', args: { p_include_cancelled: boolean }): RpcResult<Record<string, unknown>>
  rpc(name: 'get_manageable_event_duty_scopes'): RpcResult<Record<string, unknown>>
  rpc(name: 'get_event_duty_candidates', args: { p_event_id: string; p_department_id: string }): RpcResult<Record<string, unknown>>
  rpc(name: 'get_managed_event_duties', args: { p_event_id: string; p_department_id: string; p_include_cancelled: boolean }): RpcResult<Record<string, unknown>>
}

export async function getMyEventDuties(includeCancelled = false): Promise<{ duties: EventDuty[]; available: boolean }>{
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as EventDutyRpcClient
  const { data, error } = await rpc.rpc('get_my_event_duties', { p_include_cancelled: includeCancelled })

  if(error){
    console.error('[event-duties] own duties unavailable', { code: error.code ?? 'unknown' })
    return { duties: [], available: false }
  }

  return { duties: (data ?? []).map(mapDuty), available: true }
}

export async function getEventDutyManagementData(
  eventId?: string,
  departmentId?: string,
): Promise<EventDutyManagementData> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as EventDutyRpcClient
  const scopeResult = await rpc.rpc('get_manageable_event_duty_scopes')

  if(scopeResult.error){
    console.error('[event-duties] manageable scopes unavailable', { code: scopeResult.error.code ?? 'unknown' })
    return { scopes: [], selectedScope: null, candidates: [], assignments: [], available: false }
  }

  const scopes = (scopeResult.data ?? []).map(mapScope)
  const selectedScope = scopes.find((scope) => scope.eventId === eventId && scope.departmentId === departmentId)
    ?? scopes[0]
    ?? null

  if(!selectedScope) return { scopes, selectedScope, candidates: [], assignments: [], available: true }

  const args = { p_event_id: selectedScope.eventId, p_department_id: selectedScope.departmentId }
  const [candidateResult, assignmentResult] = await Promise.all([
    rpc.rpc('get_event_duty_candidates', args),
    rpc.rpc('get_managed_event_duties', { ...args, p_include_cancelled: true }),
  ])
  const available = !candidateResult.error && !assignmentResult.error
  if(!available){
    console.error('[event-duties] scoped data unavailable', {
      candidates: candidateResult.error?.code ?? null,
      assignments: assignmentResult.error?.code ?? null,
    })
  }

  return {
    scopes,
    selectedScope,
    candidates: (candidateResult.data ?? []).map(mapCandidate),
    assignments: (assignmentResult.data ?? []).map(mapManagedDuty),
    available,
  }
}

function mapDuty(row: Record<string, unknown>): EventDuty {
  return {
    assignmentId: String(row.assignment_id),
    eventId: String(row.event_id),
    eventName: String(row.event_name),
    eventDate: String(row.event_date),
    departmentId: String(row.department_id),
    departmentName: String(row.department_name),
    dutyTitle: String(row.duty_title),
    assignmentType: String(row.assignment_type),
    location: nullableString(row.location),
    startTime: nullableString(row.start_time),
    endTime: nullableString(row.end_time),
    status: String(row.assignment_status) as EventDutyStatus,
    createdAt: String(row.created_at),
  }
}

function mapManagedDuty(row: Record<string, unknown>): ManagedEventDuty {
  return {
    ...mapDuty(row),
    volunteerProfileId: String(row.volunteer_profile_id),
    volunteerName: String(row.volunteer_name),
    studentId: nullableString(row.student_id),
  }
}

function mapScope(row: Record<string, unknown>): EventDutyScope {
  return {
    eventId: String(row.event_id),
    eventName: String(row.event_name),
    eventDate: String(row.event_date),
    departmentId: String(row.department_id),
    departmentName: String(row.department_name),
  }
}

function mapCandidate(row: Record<string, unknown>): EventDutyCandidate {
  return {
    profileId: String(row.profile_id),
    fullName: String(row.full_name),
    studentId: nullableString(row.student_id),
    memberCategory: nullableString(row.member_category),
  }
}

function nullableString(value: unknown): string | null {
  return typeof value === 'string' && value.length > 0 ? value : null
}

