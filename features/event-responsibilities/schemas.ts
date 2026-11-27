import { z } from 'zod'

export const responsibilityIdSchema = z.object({
  id: z.uuid(),
  eventId: z.uuid(),
  operationId: z.uuid().optional(),
})

export const modificationRequestSchema = responsibilityIdSchema.extend({
  reason: z.string().trim().min(5).max(1000),
})

export const reopenResponsibilitySchema = responsibilityIdSchema.extend({
  note: z.string().trim().max(1000).optional(),
})

export const checklistWeightSchema = z.object({
  id: z.uuid(),
  eventId: z.uuid(),
  operationId: z.uuid(),
  importanceLevel: z.enum(['low', 'medium', 'high', 'critical']),
  performanceWeight: z.coerce.number().int().min(1).max(10),
})
