import { z } from 'zod'

export const createTemplateSchema = z.object({
  eventType: z.string().trim().min(3).max(80),
  title: z.string().trim().min(3).max(160),
  description: z.string().trim().max(2000).optional(),
})

export const updateTemplateSchema = z.object({
  id: z.uuid(),
  title: z.string().trim().min(3).max(160),
  description: z.string().trim().max(2000).optional(),
})

export const duplicateTemplateSchema = z.object({
  id: z.uuid(),
  eventType: z.string().trim().min(3).max(80),
  title: z.string().trim().min(3).max(160),
})

export const templateIdSchema = z.object({ id: z.uuid() })

export const templateItemSchema = z.object({
  id: z.uuid().optional(),
  templateId: z.uuid(),
  taskTitle: z.string().trim().min(2).max(160),
  taskDescription: z.string().trim().max(2000).optional(),
  departmentId: z.uuid(),
  priority: z.enum(['low', 'normal', 'high', 'urgent']),
  importanceLevel: z.enum(['low', 'medium', 'high', 'critical']),
  performanceWeight: z.coerce.number().int().min(1).max(10),
  defaultDeadlineDays: z.coerce.number().int().min(0).max(365),
  isRequired: z.enum(['yes', 'no']).transform((value) => value === 'yes'),
})
