import { z } from 'zod'

export const panelApprovalReviewSchema = z.object({
  applicationId: z.uuid(),
  decision: z.enum(['approved', 'rejected']),
  reason: z.string().trim().max(500).optional(),
}).superRefine((value, context) => {
  if(value.decision === 'rejected' && (!value.reason || value.reason.length < 3)){
    context.addIssue({
      code: 'custom',
      path: ['reason'],
      message: 'Enter a rejection reason.',
    })
  }
})
