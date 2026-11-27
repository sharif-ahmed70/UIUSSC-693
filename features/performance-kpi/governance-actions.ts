'use server'

import { revalidatePath } from 'next/cache'
import { z } from 'zod'
import { createServerSupabaseClient } from '@/lib/supabase/server'

type RpcClient = { rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ error: { message?: string } | null }> }
const uuid = z.uuid()
const decision = z.enum(['continue_position', 'improvement_required', 'position_change_recommended', 'role_end_recommended'])

export async function transitionKpiPeriodAction(formData: FormData) {
  const parsed = z.object({ periodId: uuid, targetStatus: z.enum(['active', 'under_review', 'archived']), reason: z.string().trim().min(3).max(1000) })
    .safeParse(values(formData, ['periodId', 'targetStatus', 'reason']))
  if (!parsed.success) return
  await call('transition_kpi_evaluation_period', { p_period_id: parsed.data.periodId, p_target_status: parsed.data.targetStatus, p_reason: parsed.data.reason })
  refreshDashboard()
}

export async function finalizeKpiPeriodAction(formData: FormData) {
  const parsed = z.object({ periodId: uuid, reason: z.string().trim().min(3).max(1000) })
    .safeParse(values(formData, ['periodId', 'reason']))
  if (!parsed.success) return
  await call('finalize_kpi_evaluation_period', { p_period_id: parsed.data.periodId, p_reason: parsed.data.reason })
  refreshDashboard()
}

export async function createReviewMeetingAction(formData: FormData) {
  const parsed = z.object({
    profileId: uuid, periodId: uuid, meetingDate: z.iso.date(), attendees: z.array(uuid).min(1),
    discussionSummary: z.string().trim().min(3).max(4000), decision,
  }).safeParse({ ...values(formData, ['profileId', 'periodId', 'meetingDate', 'discussionSummary', 'decision']), attendees: formData.getAll('attendees') })
  if (!parsed.success) return
  await call('create_performance_review_meeting', {
    p_period_id: parsed.data.periodId, p_member_profile_id: parsed.data.profileId,
    p_meeting_date: parsed.data.meetingDate, p_attendees: parsed.data.attendees,
    p_discussion_summary: parsed.data.discussionSummary, p_decision: parsed.data.decision,
  })
  refreshMember(parsed.data.profileId)
}

export async function createGovernanceRecommendationAction(formData: FormData) {
  const parsed = z.object({ profileId: uuid, periodId: uuid, meetingId: uuid, recommendation: decision, reason: z.string().trim().min(3).max(2000) })
    .safeParse(values(formData, ['profileId', 'periodId', 'meetingId', 'recommendation', 'reason']))
  if (!parsed.success) return
  await call('create_governance_performance_review', {
    p_member_profile_id: parsed.data.profileId, p_period_id: parsed.data.periodId,
    p_review_meeting_id: parsed.data.meetingId, p_recommendation: parsed.data.recommendation, p_reason: parsed.data.reason,
  })
  refreshMember(parsed.data.profileId)
}

export async function createGovernanceImprovementPlanAction(formData: FormData) {
  const parsed = z.object({
    profileId: uuid, reviewId: uuid, issue: z.string().trim().min(3).max(1000),
    actionPlan: z.string().trim().min(3).max(2000), assignedReviewerId: uuid,
    startDate: z.iso.date(), endDate: z.iso.date(), targetScore: z.coerce.number().min(0).max(100),
    successCriteria: z.string().trim().min(3).max(2000), reviewDate: z.iso.date(),
  }).refine((value) => value.endDate >= value.startDate && value.reviewDate >= value.startDate)
    .safeParse(values(formData, ['profileId', 'reviewId', 'issue', 'actionPlan', 'assignedReviewerId', 'startDate', 'endDate', 'targetScore', 'successCriteria', 'reviewDate']))
  if (!parsed.success) return
  await call('create_governance_improvement_plan', {
    p_member_profile_id: parsed.data.profileId, p_review_id: parsed.data.reviewId,
    p_issue: parsed.data.issue, p_action_plan: parsed.data.actionPlan,
    p_assigned_reviewer_id: parsed.data.assignedReviewerId, p_start_date: parsed.data.startDate,
    p_end_date: parsed.data.endDate, p_target_score: parsed.data.targetScore,
    p_success_criteria: parsed.data.successCriteria, p_review_date: parsed.data.reviewDate,
  })
  refreshMember(parsed.data.profileId)
}

export async function awardPerformanceRecognitionAction(formData: FormData) {
  const parsed = z.object({
    profileId: uuid, periodId: uuid, recognitionType: z.string().regex(/^[a-z][a-z0-9_]{1,59}$/),
    title: z.string().trim().min(3).max(160), description: z.string().trim().min(3).max(2000),
  }).safeParse(values(formData, ['profileId', 'periodId', 'recognitionType', 'title', 'description']))
  if (!parsed.success) return
  await call('award_performance_recognition', {
    p_member_profile_id: parsed.data.profileId, p_period_id: parsed.data.periodId,
    p_recognition_type: parsed.data.recognitionType, p_title: parsed.data.title, p_description: parsed.data.description,
  })
  refreshMember(parsed.data.profileId)
}

export async function requestKpiCorrectionAction(formData: FormData) {
  const parsed = z.object({ profileId: uuid, evaluationId: uuid, reason: z.string().trim().min(3).max(2000), requestedChanges: z.string().trim().min(3).max(4000) })
    .safeParse(values(formData, ['profileId', 'evaluationId', 'reason', 'requestedChanges']))
  if (!parsed.success) return
  await call('request_kpi_correction', {
    p_evaluation_id: parsed.data.evaluationId, p_reason: parsed.data.reason,
    p_requested_changes: { description: parsed.data.requestedChanges },
  })
  refreshMember(parsed.data.profileId)
}

async function call(name: string, args: Record<string, unknown>) {
  const supabase = await createServerSupabaseClient()
  const { error } = await (supabase as unknown as RpcClient).rpc(name, args)
  if (error) throw new Error(error.message || 'KPI governance operation failed')
}
function values(formData: FormData, keys: string[]) { return Object.fromEntries(keys.map((key) => [key, formData.get(key)])) }
function refreshDashboard() { revalidatePath('/admin/performance') }
function refreshMember(profileId: string) { refreshDashboard(); revalidatePath(`/admin/performance/member/${profileId}`) }
