'use server'

import { revalidatePath } from 'next/cache'
import { z } from 'zod'
import { createServerSupabaseClient } from '@/lib/supabase/server'

type RpcClient = {
  rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{
    data: unknown
    error: { message?: string } | null
  }>
}

const id = z.uuid()
const recommendation = z.enum([
  'continue_position',
  'improvement_required',
  'position_change_recommended',
  'role_end_recommended',
])

export async function createPerformanceReviewAction(formData: FormData) {
  const parsed = z.object({
    profileId: id,
    periodId: id,
    recommendation,
    reason: z.string().trim().min(3).max(2000),
  }).safeParse(values(formData, ['profileId', 'periodId', 'recommendation', 'reason']))
  if (!parsed.success) return

  await call('create_performance_review', {
    p_member_profile_id: parsed.data.profileId,
    p_period_id: parsed.data.periodId,
    p_recommendation: parsed.data.recommendation,
    p_reason: parsed.data.reason,
  })
  refresh(parsed.data.profileId)
}

export async function updatePerformanceReviewAction(formData: FormData) {
  const parsed = z.object({
    profileId: id,
    reviewId: id,
    recommendation,
    reason: z.string().trim().min(3).max(2000),
  }).safeParse(values(formData, ['profileId', 'reviewId', 'recommendation', 'reason']))
  if (!parsed.success) return

  await call('update_performance_review', {
    p_review_id: parsed.data.reviewId,
    p_recommendation: parsed.data.recommendation,
    p_reason: parsed.data.reason,
  })
  refresh(parsed.data.profileId)
}

export async function createImprovementPlanAction(formData: FormData) {
  const parsed = z.object({
    profileId: id,
    reviewId: id,
    issue: z.string().trim().min(3).max(1000),
    actionPlan: z.string().trim().min(3).max(2000),
    assignedReviewerId: id,
    reviewDate: z.iso.date(),
  }).safeParse(values(formData, ['profileId', 'reviewId', 'issue', 'actionPlan', 'assignedReviewerId', 'reviewDate']))
  if (!parsed.success) return

  await call('create_improvement_plan', {
    p_member_profile_id: parsed.data.profileId,
    p_review_id: parsed.data.reviewId,
    p_issue: parsed.data.issue,
    p_action_plan: parsed.data.actionPlan,
    p_assigned_reviewer_id: parsed.data.assignedReviewerId,
    p_review_date: parsed.data.reviewDate,
  })
  refresh(parsed.data.profileId)
}

export async function updateImprovementPlanStatusAction(formData: FormData) {
  const parsed = z.object({
    profileId: id,
    planId: id,
    status: z.enum(['active', 'completed', 'closed']),
  }).safeParse(values(formData, ['profileId', 'planId', 'status']))
  if (!parsed.success) return

  await call('update_improvement_plan_status', {
    p_plan_id: parsed.data.planId,
    p_status: parsed.data.status,
  })
  refresh(parsed.data.profileId)
}

export async function addKpiReviewNoteAction(formData: FormData) {
  const parsed = z.object({
    profileId: id,
    evaluationId: id,
    comment: z.string().trim().min(3).max(2000),
  }).safeParse(values(formData, ['profileId', 'evaluationId', 'comment']))
  if (!parsed.success) return

  await call('add_kpi_review_note', {
    p_evaluation_id: parsed.data.evaluationId,
    p_comment: parsed.data.comment,
  })
  refresh(parsed.data.profileId)
}

export async function upsertContributionReviewAction(formData: FormData) {
  const parsed = z.object({
    profileId: id,
    periodId: id,
    leadershipScore: z.coerce.number().int().min(1).max(5),
    teamworkScore: z.coerce.number().int().min(1).max(5),
    initiativeScore: z.coerce.number().int().min(1).max(5),
    problemSolvingScore: z.coerce.number().int().min(1).max(5),
    reason: z.string().trim().min(3).max(2000),
  }).safeParse(values(formData, [
    'profileId', 'periodId', 'leadershipScore', 'teamworkScore',
    'initiativeScore', 'problemSolvingScore', 'reason',
  ]))
  if (!parsed.success) return

  await call('upsert_kpi_contribution_review', {
    p_profile_id: parsed.data.profileId,
    p_period_id: parsed.data.periodId,
    p_leadership_score: parsed.data.leadershipScore,
    p_teamwork_score: parsed.data.teamworkScore,
    p_initiative_score: parsed.data.initiativeScore,
    p_problem_solving_score: parsed.data.problemSolvingScore,
    p_reason: parsed.data.reason,
  })
  refresh(parsed.data.profileId)
}

async function call(name: string, args: Record<string, unknown>) {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { error } = await rpc.rpc(name, args)
  if (error) throw new Error(error.message || 'Performance operation failed')
}

function values(formData: FormData, keys: string[]) {
  return Object.fromEntries(keys.map((key) => [key, formData.get(key)]))
}

function refresh(profileId: string) {
  revalidatePath('/admin/performance')
  revalidatePath(`/admin/performance/member/${profileId}`)
}
