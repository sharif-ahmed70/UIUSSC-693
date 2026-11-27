import Link from 'next/link'
import StatusBadge from '@/components/admin/StatusBadge'
import EmptyAdminState from '@/components/admin/EmptyAdminState'
import { formatEventDate } from '@/lib/date'
import type { ImpactEventPerformance } from '@/features/impact/analytics-types'

export default function ImpactEventPerformanceTable({ events }: { events: ImpactEventPerformance[] }){
  return (
    <section className="rounded-md border border-slate-200 bg-white shadow-sm">
      <div className="border-b border-slate-200 p-5"><h2 className="text-xl font-extrabold text-uiussc-charcoal">Event Impact Performance</h2><p className="mt-1 text-sm text-slate-600">Outcome records matching the selected reporting period.</p></div>
      {events.length === 0 ? <div className="p-5"><EmptyAdminState message="No impact records match these filters." /></div> : <>
        <div className="hidden overflow-x-auto lg:block"><table className="w-full min-w-[840px] text-left text-sm"><thead className="bg-slate-50 text-xs uppercase text-slate-500"><tr>{['Event', 'Date', 'Category', 'Volunteers', 'Hours', 'Beneficiaries', 'Status', ''].map((heading) => <th key={heading} className="px-4 py-3">{heading}</th>)}</tr></thead><tbody className="divide-y divide-slate-100">{events.map((event) => <tr key={event.eventId}><td className="px-4 py-4 font-extrabold text-uiussc-charcoal">{event.eventName}</td><td className="px-4 py-4 text-slate-600">{formatEventDate(event.eventDate)}</td><td className="px-4 py-4 text-slate-600">{event.categories.map((category) => category.name).join(', ') || 'Uncategorized'}</td><td className="px-4 py-4">{event.volunteers}</td><td className="px-4 py-4">{event.volunteerHours}</td><td className="px-4 py-4">{event.beneficiaries}</td><td className="px-4 py-4"><StatusBadge status={event.status} /></td><td className="px-4 py-4"><Link href={`/admin/impact/events/${event.eventId}`} className="font-extrabold text-uiussc-orange hover:underline focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">View details</Link></td></tr>)}</tbody></table></div>
        <div className="grid gap-3 p-4 lg:hidden">{events.map((event) => <article key={event.eventId} className="rounded-md border border-slate-200 p-4"><div className="flex items-start justify-between gap-3"><div><h3 className="font-extrabold text-uiussc-charcoal">{event.eventName}</h3><p className="mt-1 text-sm text-slate-500">{formatEventDate(event.eventDate)}</p></div><StatusBadge status={event.status} /></div><dl className="mt-4 grid grid-cols-3 gap-2 text-sm"><Metric label="Volunteers" value={event.volunteers} /><Metric label="Hours" value={event.volunteerHours} /><Metric label="Reached" value={event.beneficiaries} /></dl><Link href={`/admin/impact/events/${event.eventId}`} className="mt-4 inline-flex min-h-10 items-center font-extrabold text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">View details</Link></article>)}</div>
      </>}
    </section>
  )
}

function Metric({ label, value }: { label: string; value: number }){ return <div><dt className="text-xs font-bold uppercase text-slate-500">{label}</dt><dd className="mt-1 font-extrabold text-uiussc-charcoal">{value.toLocaleString()}</dd></div> }

