import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { KpiEvaluationSummary, KpiMember, KpiPeriod, PerformanceKpiData } from './types'

type RpcResult = PromiseLike<{ data: unknown; error: { code?: string } | null }>
type PerformanceRpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => RpcResult
}

export async function getPerformanceKpiData({
  search,
  departmentId,
  positionId,
  periodId,
}: {
  search?: string
  departmentId?: string
  positionId?: string
  periodId?: string
}): Promise<PerformanceKpiData | null> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as PerformanceRpcClient
  const [viewResult, reviewResult, manageResult] = await Promise.all([
    rpc.rpc('can_access_performance', { p_permission_key: 'performance.view' }),
    rpc.rpc('can_access_performance', { p_permission_key: 'performance.review' }),
    rpc.rpc('can_access_performance', { p_permission_key: 'performance.manage' }),
  ])
  const canView = viewResult.data === true
  if(!canView) return null

  const [periodResult, departmentResult, positionResult, memberResult] = await Promise.all([
    supabase.from('kpi_evaluation_periods' as never).select('id,name,start_date,end_date,status' as never).neq('status' as never, 'archived').order('start_date' as never, { ascending: false }),
    supabase.from('club_departments').select('id,name').eq('status', 'active').is('archived_at', null).order('name'),
    supabase.from('club_positions').select('id,name').eq('status', 'active').is('archived_at', null).order('display_order'),
    rpc.rpc('search_kpi_members', {
      p_search: search?.trim() || null,
      p_department_id: departmentId || null,
      p_position_id: positionId || null,
      p_limit: 50,
      p_offset: 0,
    }),
  ])

  if(periodResult.error || memberResult.error){
    console.error('[performance-kpi] foundation query failed', {
      periods: periodResult.error?.code ?? null,
      members: memberResult.error?.code ?? null,
    })
    return null
  }

  const periods = ((periodResult.data ?? []) as unknown as Array<Record<string, unknown>>).map(mapPeriod)
  const selectedPeriod = periods.find((period) => period.id === periodId) ?? periods[0] ?? null
  const memberRows = (memberResult.data ?? []) as Array<Record<string, unknown>>
  const members = memberRows.map(mapMember)
  let evaluations: KpiEvaluationSummary[] = []

  if(selectedPeriod && members.length > 0){
    const evaluationResult = await supabase
      .from('member_kpi_evaluations' as never)
      .select('id,profile_id,period_id,attendance_score,task_score,contribution_score,final_score,grade,calculated_at' as never)
      .eq('period_id' as never, selectedPeriod.id as never)
      .in('profile_id' as never, members.map((member) => member.profileId) as never)
    if(!evaluationResult.error){
      evaluations = ((evaluationResult.data ?? []) as unknown as Array<Record<string, unknown>>).map(mapEvaluation)
    }
  }

  return {
    canView,
    canReview: reviewResult.data === true,
    canManage: manageResult.data === true,
    periods,
    selectedPeriod,
    members,
    evaluations,
    departments: (departmentResult.data ?? []).map((department) => ({ id: department.id, name: department.name })),
    positions: (positionResult.data ?? []).map((position) => ({ id: position.id, name: position.name })),
    totalMembers: Number(memberRows[0]?.total_count ?? 0),
  }
}

function mapPeriod(row: Record<string, unknown>): KpiPeriod {
  return { id: String(row.id), name: String(row.name), startDate: String(row.start_date), endDate: String(row.end_date), status: String(row.status) }
}

function mapMember(row: Record<string, unknown>): KpiMember {
  return {
    profileId: String(row.profile_id),
    fullName: String(row.full_name),
    studentId: nullableString(row.student_id),
    departmentName: nullableString(row.department_name),
    positionName: nullableString(row.position_name),
  }
}

function mapEvaluation(row: Record<string, unknown>): KpiEvaluationSummary {
  return {
    id: String(row.id), profileId: String(row.profile_id), periodId: String(row.period_id),
    attendanceScore: Number(row.attendance_score), taskScore: Number(row.task_score),
    contributionScore: Number(row.contribution_score), finalScore: Number(row.final_score),
    grade: String(row.grade), calculatedAt: String(row.calculated_at),
  }
}

function nullableString(value: unknown){
  return typeof value === 'string' && value.length > 0 ? value : null
}
