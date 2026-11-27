import type { NotificationRow } from '@/features/notifications/queries'
import { formatDisplayDate } from '@/lib/date'

export default function MemberNotifications({ notifications, available }: { notifications: NotificationRow[]; available: boolean }){
  return (
    <section aria-labelledby="member-notifications-heading">
      <p className="text-xs font-bold uppercase text-uiussc-green">For you</p>
      <h2 id="member-notifications-heading" className="mt-1 text-2xl font-extrabold text-uiussc-navy">Member updates</h2>
      {!available ? (
        <p className="mt-4 rounded-md border border-amber-200 bg-amber-50 p-4 text-sm font-semibold text-amber-900" role="status">Member updates are temporarily unavailable.</p>
      ) : notifications.length > 0 ? (
        <div className="mt-4 grid gap-3">
          {notifications.map((notification) => (
            <article key={notification.id} className="rounded-lg border border-slate-200 bg-white p-4 shadow-sm">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="text-xs font-bold uppercase text-uiussc-green">{formatLabel(notification.category)}</span>
                <span className="text-xs font-semibold text-slate-500">{formatDisplayDate(notification.created_at)}</span>
              </div>
              <h3 className="mt-2 font-extrabold text-uiussc-navy">{notification.title}</h3>
              <p className="mt-1 text-sm leading-6 text-slate-600">{notification.message}</p>
            </article>
          ))}
        </div>
      ) : (
        <p className="mt-4 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">No member-specific updates yet.</p>
      )}
    </section>
  )
}

function formatLabel(value: string){
  return value.replaceAll('_', ' ').toLowerCase().replace(/\b\w/g, (letter) => letter.toUpperCase())
}
