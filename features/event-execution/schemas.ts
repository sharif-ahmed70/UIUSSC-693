import { z } from 'zod'

export const beginReviewSchema = z.object({ id: z.uuid() })

export const taskUpdateSchema = z.object({
  id: z.uuid(),
  updateNote: z.string().trim().min(3).max(2000),
  progressPercent: z.coerce.number().int().min(0).max(100).optional(),
  evidenceTypes: z.array(z.enum(['document', 'design', 'spreadsheet', 'presentation', 'photo', 'video', 'folder', 'other'])).max(10),
  evidenceLabels: z.array(z.string().trim().max(120)).max(10),
  evidenceUrls: z.array(z.url()).max(10),
}).superRefine((value, context) => {
  if (value.evidenceTypes.length !== value.evidenceLabels.length || value.evidenceTypes.length !== value.evidenceUrls.length) {
    context.addIssue({ code: 'custom', path: ['evidenceUrls'], message: 'Evidence rows are incomplete.' })
  }
  value.evidenceUrls.forEach((url, index) => {
    const parsed = new URL(url)
    if (parsed.protocol !== 'https:') context.addIssue({ code: 'custom', path: ['evidenceUrls', index], message: 'Evidence links must use HTTPS.' })
    if (!value.evidenceLabels[index]) context.addIssue({ code: 'custom', path: ['evidenceLabels', index], message: 'Evidence labels are required.' })
  })
})
