import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { AdvisorPerformanceSummary, MemberKpiGovernance, PerformanceGovernanceDashboard } from './governance-types'

type RpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => PromiseLike<{
    data: unknown
    error: { code?: string } | null
  }>
}

export async function getPerformanceGovernanceDashboard(periodId?: string): Promise<PerformanceGovernanceDashboard | null> {
  const rpc = await client()
  const { data, error } = await rpc.rpc('get_performance_governance_dashboard', { p_period_id: periodId || null })
  if (error || !record(data)) return null
  const action = record(data.actionCenter) ? data.actionCenter : {}
  return {
    periodId: nullable(data.periodId),
    periodStatus: nullable(data.periodStatus),
    actionCenter: {
      waitingForReview: number(action.waitingForReview),
      activeImprovementPlans: number(action.activeImprovementPlans),
      pendingFinalization: number(action.pendingFinalization),
      failedImprovementPlans: number(action.failedImprovementPlans),
      recognitionOpportunities: number(action.recognitionOpportunities),
    },
  }
}

export async function getMemberKpiGovernance(profileId: string): Promise<MemberKpiGovernance | null> {
  const rpc = await client()
  const { data, error } = await rpc.rpc('get_member_kpi_governance', { p_profile_id: profileId })
  if (error || !record(data)) return null
  return {
    meetings: list(data.meetings).filter(record).map((row) => ({
      id: string(row.id), periodId: string(row.periodId), periodName: string(row.periodName),
      meetingDate: string(row.meetingDate), attendees: list(row.attendees).filter((value): value is string => typeof value === 'string'),
      discussionSummary: string(row.discussionSummary), decision: string(row.decision),
      createdByName: string(row.createdByName), createdAt: string(row.createdAt),
    })),
    recognitions: list(data.recognitions).filter(record).map((row) => ({
      id: string(row.id), periodId: nullable(row.periodId), periodName: nullable(row.periodName),
      recognitionType: string(row.recognitionType), title: string(row.title), description: string(row.description),
      givenByName: string(row.givenByName), createdAt: string(row.createdAt),
    })),
    correctionRequests: list(data.correctionRequests).filter(record).map((row) => ({
      id: string(row.id), evaluationId: string(row.evaluationId), periodName: string(row.periodName),
      reason: string(row.reason), requestedChanges: record(row.requestedChanges) ? row.requestedChanges : {},
      status: string(row.status), reviewReason: nullable(row.reviewReason), createdAt: string(row.createdAt),
    })),
    reEvaluations: list(data.reEvaluations).filter(record).map((row) => ({
      id: string(row.id), previousPeriod: string(row.previousPeriod), previousScore: number(row.previousScore),
      currentPeriod: string(row.currentPeriod), currentScore: number(row.currentScore),
      result: string(row.result), createdAt: string(row.createdAt),
    })),
  }
}

export async function getAdvisorPerformanceSummary(year: number): Promise<AdvisorPerformanceSummary | null> {
  const rpc = await client()
  const { data, error } = await rpc.rpc('get_advisor_performance_summary', { p_year: year })
  if (error || !record(data)) return null
  return {
    year: number(data.year), totalEvaluatedMembers: number(data.totalEvaluatedMembers),
    evaluationCount: number(data.evaluationCount), averageKpi: number(data.averageKpi),
    averageAttendanceScore: number(data.averageAttendanceScore), averageTaskScore: number(data.averageTaskScore),
    activityContributionCount: number(data.activityContributionCount), improvementPlanCount: number(data.improvementPlanCount),
    completedImprovementPlans: number(data.completedImprovementPlans), recognitionCount: number(data.recognitionCount),
    departments: list(data.departments).filter(record).map((row) => ({
      department_name: string(row.department_name), member_evaluations: number(row.member_evaluations),
      average_kpi: number(row.average_kpi), attendance_score: number(row.attendance_score), task_score: number(row.task_score),
    })),
  }
}

async function client(): Promise<RpcClient> {
  return await createServerSupabaseClient() as unknown as RpcClient
}
function record(value: unknown): value is Record<string, unknown> { return typeof value === 'object' && value !== null && !Array.isArray(value) }
function list(value: unknown): unknown[] { return Array.isArray(value) ? value : [] }
function string(value: unknown): string { return typeof value === 'string' ? value : '' }
function nullable(value: unknown): string | null { return typeof value === 'string' && value ? value : null }
function number(value: unknown): number { const parsed = Number(value); return Number.isFinite(parsed) ? parsed : 0 }
