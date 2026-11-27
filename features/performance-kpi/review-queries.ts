import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type {
  MemberKpiReview,
  PerformanceDashboardAnalytics,
  PerformanceReviewer,
} from './review-types'

type RpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => PromiseLike<{
    data: unknown
    error: { code?: string; message?: string } | null
  }>
}

export async function getPerformanceDashboardAnalytics(
  periodId?: string,
  departmentId?: string,
): Promise<PerformanceDashboardAnalytics | null> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { data, error } = await rpc.rpc('get_performance_dashboard', {
    p_period_id: periodId || null,
    p_department_id: departmentId || null,
  })
  if (error || !isRecord(data)) return null

  const summary = isRecord(data.summary) ? data.summary : {}
  return {
    periodId: nullableString(data.periodId),
    summary: {
      totalEvaluated: number(summary.totalEvaluated),
      averageScore: number(summary.averageScore),
      excellentPerformers: number(summary.excellentPerformers),
      reviewRequired: number(summary.reviewRequired),
    },
    departments: array(data.departments).filter(isRecord).map((row) => ({
      departmentId: nullableString(row.departmentId),
      departmentName: string(row.departmentName, 'Unassigned'),
      memberCount: number(row.memberCount),
      averageScore: number(row.averageScore),
      taskScore: number(row.taskScore),
      attendanceScore: number(row.attendanceScore),
      reviewRequired: number(row.reviewRequired),
    })),
  }
}

export async function getMemberKpiReview(
  profileId: string,
  periodId?: string,
): Promise<MemberKpiReview | null> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { data, error } = await rpc.rpc('get_member_kpi_review', {
    p_profile_id: profileId,
    p_period_id: periodId || null,
  })
  if (error || !isRecord(data) || !isRecord(data.member) || !isRecord(data.period) || !isRecord(data.evaluation)) {
    return null
  }

  const member = data.member
  const period = data.period
  const evaluation = data.evaluation
  return {
    member: {
      profileId: string(member.profileId),
      fullName: string(member.fullName),
      studentId: nullableString(member.studentId),
      positionName: string(member.positionName),
      positionStart: nullableString(member.positionStart),
      departmentName: string(member.departmentName),
      joinDate: nullableString(member.joinDate),
    },
    period: {
      id: string(period.id),
      name: string(period.name),
      startDate: string(period.startDate),
      endDate: string(period.endDate),
      status: string(period.status),
    },
    evaluation: {
      id: string(evaluation.id),
      totalRequiredSessions: number(evaluation.total_required_sessions),
      attendedSessions: number(evaluation.attended_sessions),
      attendancePercentage: number(evaluation.attendance_percentage),
      attendanceScore: number(evaluation.attendance_score),
      assignedTasks: number(evaluation.assigned_tasks),
      completedTasks: number(evaluation.completed_tasks),
      onTimeTasks: number(evaluation.on_time_tasks),
      delayedTasks: number(evaluation.delayed_tasks),
      approvedSubmissions: number(evaluation.approved_submissions),
      revisionRequests: number(evaluation.revision_requests),
      rejectedSubmissions: number(evaluation.rejected_submissions),
      taskCompletionScore: number(evaluation.task_completion_score),
      deadlineScore: number(evaluation.deadline_score),
      qualityScore: number(evaluation.quality_score),
      taskScore: number(evaluation.task_score),
      contributionScore: number(evaluation.contribution_score),
      finalScore: number(evaluation.final_score),
      grade: string(evaluation.grade),
      calculatedAt: string(evaluation.calculated_at),
    },
    contributionReviews: array(data.contributionReviews).filter(isRecord).map((row) => ({
      id: string(row.id), reviewerId: string(row.reviewerId), reviewerName: string(row.reviewerName),
      leadershipScore: number(row.leadershipScore), teamworkScore: number(row.teamworkScore),
      initiativeScore: number(row.initiativeScore), problemSolvingScore: number(row.problemSolvingScore),
      reason: string(row.reason), updatedAt: string(row.updatedAt),
    })),
    reviewNotes: array(data.reviewNotes).filter(isRecord).map((row) => ({
      id: string(row.id), reviewerName: string(row.reviewerName),
      comment: string(row.comment), createdAt: string(row.createdAt),
    })),
    timeline: array(data.timeline).filter(isRecord).map((row) => ({
      eventId: string(row.eventId), eventTitle: string(row.eventTitle), eventDate: string(row.eventDate),
      role: string(row.role), assignedTasks: number(row.assignedTasks), completedTasks: number(row.completedTasks),
      approvedTasks: number(row.approvedTasks), delayedTasks: number(row.delayedTasks),
      revisionCount: number(row.revisionCount), contributionStatus: string(row.contributionStatus),
    })),
    trends: array(data.trends).filter(isRecord).map((row) => ({
      periodId: string(row.periodId), periodName: string(row.periodName), finalScore: number(row.finalScore),
      grade: string(row.grade), calculatedAt: string(row.calculatedAt),
    })),
    performanceReviews: array(data.performanceReviews).filter(isRecord).map((row) => ({
      id: string(row.id), periodId: string(row.periodId), periodName: string(row.periodName),
      reviewerId: string(row.reviewerId), reviewerName: string(row.reviewerName),
      recommendation: string(row.recommendation) as MemberKpiReview['performanceReviews'][number]['recommendation'],
      reason: string(row.reason), createdAt: string(row.createdAt), updatedAt: string(row.updatedAt),
    })),
    improvementPlans: array(data.improvementPlans).filter(isRecord).map((row) => ({
      id: string(row.id), reviewId: string(row.reviewId), issue: string(row.issue), actionPlan: string(row.actionPlan),
      assignedReviewerId: string(row.assignedReviewerId), assignedReviewerName: string(row.assignedReviewerName),
      reviewDate: string(row.reviewDate), status: string(row.status) as MemberKpiReview['improvementPlans'][number]['status'],
      createdAt: string(row.createdAt), updatedAt: string(row.updatedAt),
    })),
  }
}

export async function getPerformanceReviewers(): Promise<PerformanceReviewer[]> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { data, error } = await rpc.rpc('get_performance_reviewers')
  if (error) return []
  return array(data).filter(isRecord).map((row) => ({
    profileId: string(row.profile_id),
    fullName: string(row.full_name),
    positionName: string(row.position_name),
  }))
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}

function array(value: unknown): unknown[] {
  return Array.isArray(value) ? value : []
}

function string(value: unknown, fallback = ''): string {
  return typeof value === 'string' ? value : fallback
}

function nullableString(value: unknown): string | null {
  return typeof value === 'string' && value.length > 0 ? value : null
}

function number(value: unknown): number {
  const parsed = Number(value)
  return Number.isFinite(parsed) ? parsed : 0
}
