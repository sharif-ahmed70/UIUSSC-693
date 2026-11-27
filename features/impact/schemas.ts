import { z } from 'zod'

const nonnegativeNumber = z.coerce.number().finite().min(0)
const nonnegativeInteger = z.coerce.number().int().min(0)

export const saveImpactRecordSchema = z.object({
  eventId: z.uuid(),
  participantCount: nonnegativeInteger,
  volunteerCount: nonnegativeInteger,
  volunteerHours: nonnegativeNumber,
  beneficiaryCount: nonnegativeInteger,
  directBeneficiaryCount: nonnegativeInteger,
  indirectBeneficiaryCount: nonnegativeInteger,
  budgetUsed: nonnegativeNumber,
  donationAmount: nonnegativeNumber,
  impactSummary: z.string().trim().min(10).max(5000),
  successNotes: z.string().trim().max(5000),
  challenges: z.string().trim().max(5000),
  categoryIds: z.array(z.uuid()).max(20),
  sdgIds: z.array(z.uuid()).max(17),
}).superRefine((value, context) => {
  if(value.participantCount < value.volunteerCount){
    context.addIssue({ code: 'custom', path: ['participantCount'], message: 'Participants cannot be fewer than volunteers.' })
  }
  if(value.beneficiaryCount < value.directBeneficiaryCount + value.indirectBeneficiaryCount){
    context.addIssue({ code: 'custom', path: ['beneficiaryCount'], message: 'Total beneficiaries must cover direct and indirect beneficiaries.' })
  }
})

export const impactRecordIdSchema = z.uuid()
export const rejectImpactSchema = z.object({
  impactRecordId: z.uuid(),
  reason: z.string().trim().min(5).max(1000),
})


export const impactReasonSchema = rejectImpactSchema

export const correctionRequestSchema = z.object({
  impactRecordId: z.uuid(),
  reason: z.string().trim().min(5).max(2000),
  participantCount: nonnegativeInteger,
  volunteerCount: nonnegativeInteger,
  volunteerHours: nonnegativeNumber,
  beneficiaryCount: nonnegativeInteger,
  directBeneficiaryCount: nonnegativeInteger,
  indirectBeneficiaryCount: nonnegativeInteger,
  budgetUsed: nonnegativeNumber,
  donationAmount: nonnegativeNumber,
  impactSummary: z.string().trim().min(10).max(5000),
  successNotes: z.string().trim().max(5000),
  challenges: z.string().trim().max(5000),
}).superRefine((value, context) => {
  if(value.participantCount < value.volunteerCount){
    context.addIssue({ code: 'custom', path: ['participantCount'], message: 'Participants cannot be fewer than volunteers.' })
  }
  if(value.beneficiaryCount < value.directBeneficiaryCount + value.indirectBeneficiaryCount){
    context.addIssue({ code: 'custom', path: ['beneficiaryCount'], message: 'Total beneficiaries must cover direct and indirect beneficiaries.' })
  }
})

export const correctionReviewSchema = z.object({
  requestId: z.uuid(),
  decision: z.enum(['approved', 'rejected']),
  reason: z.string().trim().min(5).max(2000),
})

export const reportingPeriodSchema = z.object({
  year: z.coerce.number().int().min(2000).max(2200),
  status: z.enum(['draft', 'reviewed', 'finalized']),
  reason: z.string().trim().min(5).max(2000),
})
