import { z } from 'zod'

export const impactDashboardFiltersSchema = z.object({
  year: z.coerce.number().int().min(2000).max(2200),
  month: z.preprocess((value) => value === '' || value === undefined ? null : value, z.coerce.number().int().min(1).max(12).nullable()),
  categoryId: z.preprocess((value) => value === '' || value === undefined ? null : value, z.uuid().nullable()),
  status: z.enum(['all', 'trusted', 'draft', 'submitted', 'verified', 'published']).default('trusted'),
})

