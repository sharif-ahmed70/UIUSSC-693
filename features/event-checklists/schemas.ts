import { z } from 'zod'

const uuid = z.string().uuid()
const nullableUuid = z.preprocess((value) => value === '' ? null : value, uuid.nullable())
const nullableDate = z.preprocess((value) => value === '' ? null : value, z.string().datetime({ local: true }).nullable())

export const loadChecklistSchema = z.object({
  eventId: uuid,
  operationId: uuid,
  eventType: z.literal('blood_donation'),
})

export const checklistTaskSchema = z.object({
  id: uuid.optional(),
  eventId: uuid,
  operationId: uuid,
  taskTitle: z.string().trim().min(2).max(160),
  taskDescription: z.string().trim().max(2000).default(''),
  departmentId: uuid,
  priority: z.enum(['low', 'normal', 'high', 'urgent']),
  dueAt: nullableDate,
  assignedToProfileId: nullableUuid,
  isRequired: z.enum(['yes', 'no']).transform((value) => value === 'yes'),
})

export const checklistTaskIdSchema = z.object({
  id: uuid,
  eventId: uuid,
  operationId: uuid,
})

export const publishChecklistSchema = z.object({
  eventId: uuid,
  operationId: uuid,
})
