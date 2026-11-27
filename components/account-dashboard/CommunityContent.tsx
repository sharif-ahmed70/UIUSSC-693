import Link from 'next/link'
import EventCard from '@/components/EventCard'
import NoticeCard from '@/components/NoticeCard'
import type { CommunityDashboardData } from '@/features/account-dashboard/types'

export default function CommunityContent({ data, showEvents = true }: { data: CommunityDashboardData; showEvents?: boolean }){
  return (
    <div className="space-y-8">
      {showEvents && <section aria-labelledby="upcoming-events-heading">
        <SectionHeading id="upcoming-events-heading" title="Upcoming club events" href="/events" linkLabel="View all events" />
        {data.events.length > 0 ? (
          <div className="mt-4 grid gap-5 md:grid-cols-2 xl:grid-cols-3">
            {data.events.map((event) => <EventCard key={event.id} event={event} />)}
          </div>
        ) : <EmptyMessage message="No upcoming public events are scheduled." />}
      </section>}

      <section aria-labelledby="announcements-heading">
        <SectionHeading id="announcements-heading" title="Club announcements" href="/notices" linkLabel="View all notices" />
        {data.notices.length > 0 ? (
          <div className="mt-4 grid gap-5 lg:grid-cols-3">
            {data.notices.map((notice) => <NoticeCard key={notice.id} notice={notice} />)}
          </div>
        ) : <EmptyMessage message="No published announcements are available." />}
      </section>

      <section aria-labelledby="social-activity-heading">
        <SectionHeading id="social-activity-heading" title="Social activity updates" href="/gallery" linkLabel="Open gallery" />
        {data.activities.length > 0 ? (
          <div className="mt-4 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
            {data.activities.map((activity) => (
              <article key={activity.id} className="overflow-hidden rounded-lg border border-slate-200 bg-white shadow-sm">
                <div className="aspect-[4/3] bg-slate-100">
                  <img src={activity.imageUrl} alt={activity.caption ?? activity.title} className="h-full w-full object-cover" />
                </div>
                <div className="p-4">
                  <p className="text-xs font-bold uppercase text-uiussc-green">{activity.category}</p>
                  <h3 className="mt-2 font-bold text-uiussc-navy">{activity.caption ?? activity.title}</h3>
                </div>
              </article>
            ))}
          </div>
        ) : <EmptyMessage message="Recent social activity updates will appear here." />}
      </section>
    </div>
  )
}

function SectionHeading({ id, title, href, linkLabel }: { id: string; title: string; href: string; linkLabel: string }){
  return (
    <div className="flex flex-wrap items-end justify-between gap-3">
      <h2 id={id} className="text-2xl font-extrabold text-uiussc-navy">{title}</h2>
      <Link href={href} className="rounded-md text-sm font-bold text-uiussc-green focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-green/20">{linkLabel}</Link>
    </div>
  )
}

function EmptyMessage({ message }: { message: string }){
  return <p className="mt-4 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">{message}</p>
}
