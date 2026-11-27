'use server'

import { revalidatePath } from 'next/cache'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import {
  correctionRequestSchema,
  correctionReviewSchema,
  impactReasonSchema,
  impactRecordIdSchema,
  rejectImpactSchema,
  reportingPeriodSchema,
  saveImpactRecordSchema,
} from './schemas'
import type { ImpactActionState } from './types'

type RpcClient = {
  rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ data: unknown; error: { message?: string } | null }>
}

function field(formData: FormData, name: string){
  const value = formData.get(name)
  return typeof value === 'string' ? value : ''
}

export async function saveImpactRecordAction(_state: ImpactActionState, formData: FormData): Promise<ImpactActionState> {
  const parsed = saveImpactRecordSchema.safeParse({
    eventId: field(formData, 'eventId'),
    participantCount: field(formData, 'participantCount'), volunteerCount: field(formData, 'volunteerCount'), volunteerHours: field(formData, 'volunteerHours'),
    beneficiaryCount: field(formData, 'beneficiaryCount'), directBeneficiaryCount: field(formData, 'directBeneficiaryCount'), indirectBeneficiaryCount: field(formData, 'indirectBeneficiaryCount'),
    budgetUsed: field(formData, 'budgetUsed'), donationAmount: field(formData, 'donationAmount'),
    impactSummary: field(formData, 'impactSummary'), successNotes: field(formData, 'successNotes'), challenges: field(formData, 'challenges'),
    categoryIds: formData.getAll('categoryIds'), sdgIds: formData.getAll('sdgIds'),
  })
  if(!parsed.success) return { status: 'error', message: parsed.error.issues[0]?.message ?? 'Review the impact data.' }

  const rpc = await rpcClient()
  const { error } = await rpc.rpc('save_event_impact_record', {
    p_event_id: parsed.data.eventId,
    p_participant_count: parsed.data.participantCount, p_volunteer_count: parsed.data.volunteerCount, p_volunteer_hours: parsed.data.volunteerHours,
    p_beneficiary_count: parsed.data.beneficiaryCount, p_direct_beneficiary_count: parsed.data.directBeneficiaryCount, p_indirect_beneficiary_count: parsed.data.indirectBeneficiaryCount,
    p_budget_used: parsed.data.budgetUsed, p_donation_amount: parsed.data.donationAmount,
    p_impact_summary: parsed.data.impactSummary, p_success_notes: parsed.data.successNotes || null, p_challenges: parsed.data.challenges || null,
    p_category_ids: parsed.data.categoryIds, p_sdg_ids: parsed.data.sdgIds,
  })
  if(error) return { status: 'error', message: error.message ?? 'Impact record could not be saved.' }
  revalidateImpact()
  return { status: 'success', message: 'Impact draft saved.' }
}

export async function submitImpactRecordAction(formData: FormData){
  return lifecycleAction('submit_event_impact_record', formData)
}

export async function startImpactVerificationAction(formData: FormData){
  return lifecycleAction('start_impact_verification', formData)
}

export async function verifyImpactRecordAction(formData: FormData){
  return lifecycleAction('verify_event_impact_record', formData)
}

export async function publishImpactRecordAction(formData: FormData){
  return lifecycleAction('publish_event_impact_record', formData)
}

export async function reopenImpactRecordAction(formData: FormData){
  return lifecycleAction('reopen_impact_record_for_revision', formData)
}

export async function rejectImpactRecordAction(formData: FormData){
  return reasonAction('reject_event_impact_record', formData)
}

export async function requestImpactRevisionAction(formData: FormData){
  return reasonAction('request_impact_record_revision', formData)
}

export async function createImpactCorrectionRequestAction(
  _state: ImpactActionState,
  formData: FormData,
): Promise<ImpactActionState> {
  const parsed = correctionRequestSchema.safeParse({
    impactRecordId: field(formData, 'impactRecordId'),
    reason: field(formData, 'reason'),
    participantCount: field(formData, 'participantCount'),
    volunteerCount: field(formData, 'volunteerCount'),
    volunteerHours: field(formData, 'volunteerHours'),
    beneficiaryCount: field(formData, 'beneficiaryCount'),
    directBeneficiaryCount: field(formData, 'directBeneficiaryCount'),
    indirectBeneficiaryCount: field(formData, 'indirectBeneficiaryCount'),
    budgetUsed: field(formData, 'budgetUsed'),
    donationAmount: field(formData, 'donationAmount'),
    impactSummary: field(formData, 'impactSummary'),
    successNotes: field(formData, 'successNotes'),
    challenges: field(formData, 'challenges'),
  })
  if(!parsed.success) return { status: 'error', message: parsed.error.issues[0]?.message ?? 'Review the correction details.' }

  const { impactRecordId, reason, ...proposedValues } = parsed.data
  const rpc = await rpcClient()
  const { error } = await rpc.rpc('create_impact_correction_request', {
    p_impact_record_id: impactRecordId,
    p_reason: reason,
    p_proposed_values: snakeCaseCorrection(proposedValues),
  })
  if(error) return { status: 'error', message: error.message ?? 'Correction request could not be created.' }
  revalidateImpact()
  return { status: 'success', message: 'Correction request submitted for independent review.' }
}

export async function reviewImpactCorrectionAction(formData: FormData){
  const parsed = correctionReviewSchema.safeParse({
    requestId: field(formData, 'requestId'),
    decision: field(formData, 'decision'),
    reason: field(formData, 'reason'),
  })
  if(!parsed.success) return
  const rpc = await rpcClient()
  const { error } = await rpc.rpc('review_impact_correction_request', {
    p_request_id: parsed.data.requestId,
    p_decision: parsed.data.decision,
    p_reason: parsed.data.reason,
  })
  if(error) console.error('[impact] correction review failed')
  revalidateImpact()
}

export async function transitionImpactReportingPeriodAction(formData: FormData){
  const parsed = reportingPeriodSchema.safeParse({
    year: field(formData, 'year'),
    status: field(formData, 'status'),
    reason: field(formData, 'reason'),
  })
  if(!parsed.success) return
  const rpc = await rpcClient()
  const { error } = await rpc.rpc('transition_impact_reporting_period', {
    p_year: parsed.data.year,
    p_status: parsed.data.status,
    p_reason: parsed.data.reason,
  })
  if(error) console.error('[impact] reporting period transition failed')
  revalidateImpact()
}

async function reasonAction(name: string, formData: FormData){
  const parsed = impactReasonSchema.safeParse({
    impactRecordId: field(formData, 'impactRecordId'),
    reason: field(formData, 'reason'),
  })
  if(!parsed.success) return
  const rpc = await rpcClient()
  const { error } = await rpc.rpc(name, {
    p_impact_record_id: parsed.data.impactRecordId,
    p_reason: parsed.data.reason,
  })
  if(error) console.error(`[impact] ${name} failed`)
  revalidateImpact()
}

async function lifecycleAction(name: string, formData: FormData){
  const id = impactRecordIdSchema.safeParse(field(formData, 'impactRecordId'))
  if(!id.success) return
  const rpc = await rpcClient()
  const { error } = await rpc.rpc(name, { p_impact_record_id: id.data })
  if(error) console.error(`[impact] ${name} failed`)
  revalidateImpact()
}

async function rpcClient(): Promise<RpcClient> {
  return await createServerSupabaseClient() as unknown as RpcClient
}

function revalidateImpact(){
  revalidatePath('/admin/impact')
  revalidatePath('/admin/impact/quality')
  revalidatePath('/admin/impact/dashboard')
}

function snakeCaseCorrection(values: Omit<ReturnType<typeof correctionRequestSchema.parse>, 'impactRecordId' | 'reason'>){
  return {
    participant_count: values.participantCount,
    volunteer_count: values.volunteerCount,
    volunteer_hours: values.volunteerHours,
    beneficiary_count: values.beneficiaryCount,
    direct_beneficiary_count: values.directBeneficiaryCount,
    indirect_beneficiary_count: values.indirectBeneficiaryCount,
    budget_used: values.budgetUsed,
    donation_amount: values.donationAmount,
    impact_summary: values.impactSummary,
    success_notes: values.successNotes,
    challenges: values.challenges,
  }
}
