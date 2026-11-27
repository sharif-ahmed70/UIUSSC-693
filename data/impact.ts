export const impact = [
  { id: 'i1', label: 'Volunteers', value: '500+' },
  { id: 'i2', label: 'Events', value: '50+' },
  { id: 'i3', label: 'Donation Campaigns', value: '20+' },
  { id: 'i4', label: 'Blood Donors Connected', value: '1000+' }
]
export const impactMonths = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
] as const

export const impactStatusOptions = [
  { value: 'trusted', label: 'Verified and published' },
  { value: 'all', label: 'All records' },
  { value: 'draft', label: 'Draft' },
  { value: 'submitted', label: 'Submitted' },
  { value: 'verified', label: 'Verified' },
  { value: 'published', label: 'Published' },
] as const


