import Link from 'next/link'
import type { PublicEvent } from '@/features/events/types'
import { formatEventDate } from '@/lib/date'

export default function MemberUpcomingEvents({ events, registrationStatusByEventId }: { events: PublicEvent[]; registrationStatusByEventId: Record<string, string> }){
  return (
    <section aria-labelledby="member-events-heading">
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <p className="text-xs font-bold uppercase text-uiussc-green">Get involved</p>
          <h2 id="member-events-heading" className="mt-1 text-2xl font-extrabold text-uiussc-navy">Upcoming events</h2>
        </div>
        <Link href="/events" className="rounded-md text-sm font-bold text-uiussc-green focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-green/20">View all events</Link>
      </div>
      {events.length > 0 ? (
        <div className="mt-4 grid gap-5 lg:grid-cols-3">
          {events.map((event) => {
            const registrationStatus = registrationStatusByEventId[event.id]
            return (
              <article key={event.id} className="flex h-full flex-col rounded-lg border border-slate-200 bg-white p-5 shadow-sm transition hover:-translate-y-0.5 hover:shadow-lg">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="text-xs font-bold uppercase text-uiussc-green">{event.category}</span>
                  <span className={`rounded-full px-3 py-1 text-xs font-bold ${registrationStatus ? 'bg-emerald-100 text-emerald-800' : event.registrationOpen ? 'bg-blue-50 text-blue-800' : 'bg-slate-100 text-slate-600'}`}>
                    {registrationStatus ? formatLabel(registrationStatus) : event.registrationOpen ? 'Registration open' : 'Registration closed'}
                  </span>
                </div>
                <h3 className="mt-3 text-lg font-extrabold text-uiussc-navy">{event.title}</h3>
                <p className="mt-2 text-sm font-semibold text-slate-500">{formatEventDate(event.eventDate)} · {event.location}</p>
                <p className="mt-3 flex-1 text-sm leading-6 text-slate-600">{event.summary}</p>
                <Link href={`/events/${event.slug}`} className="mt-4 inline-flex min-h-11 items-center text-sm font-bold text-uiussc-navy transition hover:text-uiussc-green focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-green/20">
                  {registrationStatus ? 'View details' : event.registrationOpen ? 'View and register' : 'View details'}
                </Link>
              </article>
            )
          })}
        </div>
      ) : (
        <p className="mt-4 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">No upcoming published events are scheduled.</p>
      )}
    </section>
  )
}

function formatLabel(value: string){
  return value.replaceAll('_', ' ').replace(/\b\w/g, (letter) => letter.toUpperCase())
}
