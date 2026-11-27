import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { ImpactManagementData, ImpactRecord, ImpactStatus } from './types'

type RpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => PromiseLike<{ data: unknown; error: { code?: string; message?: string } | null }>
}

export async function getImpactManagementData(): Promise<ImpactManagementData | null> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const result = await rpc.rpc('get_impact_management_data')
  if(result.error || !result.data){
    console.error('[impact] permission-gated management query failed', result.error?.code ?? null)
    return null
  }

  const data = result.data as Record<string, unknown>
  const events = rows(data.events).map((event) => ({
    id: String(event.id), title: String(event.title), eventDate: String(event.eventDate),
  }))
  const records = rows(data.records).map((record): ImpactRecord => ({
    id: String(record.id), eventId: String(record.eventId), eventTitle: String(record.eventTitle), eventDate: String(record.eventDate),
    status: String(record.status) as ImpactStatus,
    participantCount: number(record.participantCount), volunteerCount: number(record.volunteerCount), volunteerHours: number(record.volunteerHours),
    beneficiaryCount: number(record.beneficiaryCount), directBeneficiaryCount: number(record.directBeneficiaryCount), indirectBeneficiaryCount: number(record.indirectBeneficiaryCount),
    budgetUsed: number(record.budgetUsed), donationAmount: number(record.donationAmount),
    impactSummary: nullableString(record.impactSummary), successNotes: nullableString(record.successNotes), challenges: nullableString(record.challenges),
    rejectionReason: nullableString(record.rejectionReason), categoryIds: values(record.categoryIds), sdgIds: values(record.sdgIds), updatedAt: String(record.updatedAt),
  }))
  const recordEventIds = new Set(records.map((record) => record.eventId))

  return {
    canManage: data.canManage === true,
    canVerify: data.canVerify === true,
    events,
    eventsNeedingImpact: events.filter((event) => !recordEventIds.has(event.id)),
    categories: rows(data.categories).map((category) => ({ id: String(category.id), name: String(category.name) })),
    sdgs: rows(data.sdgs).map((sdg) => ({ id: String(sdg.id), goalNumber: number(sdg.goalNumber), name: String(sdg.name) })),
    records,
  }
}

function rows(value: unknown){ return Array.isArray(value) ? value as Array<Record<string, unknown>> : [] }
function values(value: unknown){ return Array.isArray(value) ? value.map(String) : [] }
function number(value: unknown){ const parsed = Number(value); return Number.isFinite(parsed) ? parsed : 0 }
function nullableString(value: unknown){
  return typeof value === 'string' && value.length > 0 ? value : null
}



