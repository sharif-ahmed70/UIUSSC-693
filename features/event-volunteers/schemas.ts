import { z } from 'zod'
import { parseDhakaLocalDateTime } from '@/lib/date'

const optionalText = z.string().trim().max(200).optional().transform((value) => value || undefined)

export const assignEventVolunteerSchema = z.object({
  eventId: z.string().uuid(),
  departmentId: z.string().uuid(),
  volunteerProfileId: z.string().uuid(),
  dutyTitle: z.string().trim().min(2).max(160),
  assignmentType: z.string().trim().regex(/^[a-z][a-z0-9_]{1,39}$/),
  location: optionalText,
  startTime: z.string().optional().transform((value) => value || undefined),
  endTime: z.string().optional().transform((value) => value || undefined),
}).refine((data) => Boolean(data.startTime) === Boolean(data.endTime), {
  message: 'Provide both start and end time.',
  path: ['endTime'],
}).refine((data) => !data.startTime || !Number.isNaN(parseDhakaLocalDateTime(data.startTime).getTime()), {
  message: 'Duty start time is invalid.',
  path: ['startTime'],
}).refine((data) => !data.endTime || !Number.isNaN(parseDhakaLocalDateTime(data.endTime).getTime()), {
  message: 'Duty end time is invalid.',
  path: ['endTime'],
}).refine((data) => !data.startTime || !data.endTime || parseDhakaLocalDateTime(data.endTime) > parseDhakaLocalDateTime(data.startTime), {
  message: 'Duty end time must be after the start time.',
  path: ['endTime'],
})

export const changeEventVolunteerStatusSchema = z.object({
  id: z.string().uuid(),
  status: z.enum(['confirmed', 'completed', 'cancelled']),
  reason: z.string().trim().max(500).optional().transform((value) => value || undefined),
}).refine((data) => data.status !== 'cancelled' || Boolean(data.reason), {
  message: 'A cancellation reason is required.',
  path: ['reason'],
})
