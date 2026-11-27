import { z } from 'zod'

export const createKpiPeriodSchema = z.object({
  name: z.string().trim().min(3).max(120),
  startDate: z.iso.date(),
  endDate: z.iso.date(),
}).refine((value) => value.endDate >= value.startDate, {
  message: 'End date must be on or after the start date.',
  path: ['endDate'],
})

export const calculateKpiSchema = z.object({
  profileId: z.uuid(),
  periodId: z.uuid(),
})
