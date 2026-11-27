import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { ImpactQualityDashboard, ImpactStatus } from './types'
import { getImpactManagementData } from './queries'

type RpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => PromiseLike<{
    data: unknown
    error: { code?: string; message?: string } | null
  }>
}

export async function getImpactQualityDashboard(year: number): Promise<ImpactQualityDashboard | null> {
  const permissions = await getImpactManagementData()
  if(!permissions) return null

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const { data, error } = await rpc.rpc('get_impact_quality_dashboard', { p_year: year })

  if(error || !data){
    console.error('[impact] permission-gated quality query failed', error?.code ?? null)
    return null
  }

  const value = object(data)
  const period = object(value.period)
  const overview = object(value.overview)
  const issues = object(value.issues)

  return {
    year: number(value.year),
    canManage: permissions.canManage,
    canVerify: permissions.canVerify,
    period: {
      id: nullableString(period.id),
      status: period.status === 'reviewed' || period.status === 'finalized' ? period.status : 'draft',
      reviewedAt: nullableString(period.reviewedAt),
      finalizedAt: nullableString(period.finalizedAt),
    },
    overview: {
      totalEvents: number(overview.totalEvents),
      completeImpactRecords: number(overview.completeImpactRecords),
      pendingVerification: number(overview.pendingVerification),
      missingImpactRecords: number(overview.missingImpactRecords),
      correctionRequests: number(overview.correctionRequests),
      dataCompletionPercentage: number(overview.dataCompletionPercentage),
      readinessPercentage: number(overview.readinessPercentage),
      pendingCorrections: number(overview.pendingCorrections),
    },
    missingEvents: rows(value.missingEvents).map((row) => ({
      eventId: String(row.eventId),
      eventName: String(row.eventName),
      eventDate: String(row.eventDate),
      responsibleDepartment: String(row.responsibleDepartment),
    })),
    verificationQueue: rows(value.verificationQueue).map((row) => ({
      impactRecordId: String(row.impactRecordId),
      eventId: String(row.eventId),
      eventName: String(row.eventName),
      eventDate: String(row.eventDate),
      submittedBy: nullableString(row.submittedBy),
      submittedAt: nullableString(row.submittedAt),
      status: String(row.status) as ImpactStatus,
      completenessScore: number(row.completenessScore),
      requiredComplete: row.requiredComplete === true,
    })),
    correctionRequests: rows(value.correctionRequests).map((row) => ({
      id: String(row.id),
      impactRecordId: String(row.impactRecordId),
      eventId: String(row.eventId),
      eventName: String(row.eventName),
      requestedBy: String(row.requestedBy),
      reason: String(row.reason),
      status: row.status === 'approved' || row.status === 'rejected' ? row.status : 'pending',
      createdAt: String(row.createdAt),
      reviewedBy: nullableString(row.reviewedBy),
      reviewedAt: nullableString(row.reviewedAt),
      reviewReason: nullableString(row.reviewReason),
    })),
    issues: {
      missingImpactRecords: number(issues.missingImpactRecords),
      unverifiedRecords: number(issues.unverifiedRecords),
      pendingCorrections: number(issues.pendingCorrections),
    },
  }
}

function object(value: unknown): Record<string, unknown> {
  return value && typeof value === 'object' && !Array.isArray(value) ? value as Record<string, unknown> : {}
}

function rows(value: unknown): Array<Record<string, unknown>> {
  return Array.isArray(value) ? value.filter((row) => row && typeof row === 'object') as Array<Record<string, unknown>> : []
}

function number(value: unknown): number {
  const parsed = Number(value)
  return Number.isFinite(parsed) ? parsed : 0
}

function nullableString(value: unknown): string | null {
  return typeof value === 'string' && value.length > 0 ? value : null
}



