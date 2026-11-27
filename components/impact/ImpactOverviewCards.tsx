import type { ImpactDashboardOverview } from '@/features/impact/analytics-types'

export default function ImpactOverviewCards({ overview }: { overview: ImpactDashboardOverview }){
  const cards = [
    ['Total Events', overview.totalEvents.toLocaleString()],
    ['Total Volunteers', overview.totalVolunteers.toLocaleString()],
    ['Volunteer Hours', `${overview.totalVolunteerHours.toLocaleString()} hrs`],
    ['Beneficiaries Reached', overview.totalBeneficiaries.toLocaleString()],
    ['Impact Records', overview.totalImpactRecords.toLocaleString()],
    ['Published Activities', overview.publishedActivities.toLocaleString()],
  ]
  return <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3" aria-label="Impact overview">{cards.map(([label, value]) => <article key={label} className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><p className="text-xs font-bold uppercase text-slate-500">{label}</p><p className="mt-2 text-3xl font-extrabold text-uiussc-charcoal">{value}</p></article>)}</section>
}

