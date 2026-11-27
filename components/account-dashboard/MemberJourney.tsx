import type { MemberJourneyMilestone } from '@/features/account-dashboard/types'
import { formatDisplayDate } from '@/lib/date'

export default function MemberJourney({ milestones }: { milestones: MemberJourneyMilestone[] }){
  return (
    <section aria-labelledby="member-journey-heading">
      <p className="text-xs font-bold uppercase text-uiussc-green">My progress</p>
      <h2 id="member-journey-heading" className="mt-1 text-2xl font-extrabold text-uiussc-navy">Volunteer journey</h2>
      {milestones.length > 0 ? (
        <ol className="mt-5 grid gap-0">
          {milestones.map((milestone, index) => (
            <li key={milestone.id} className="grid grid-cols-[1.5rem_1fr] gap-3">
              <div className="flex flex-col items-center">
                <span className="mt-1 size-3 rounded-full bg-uiussc-green ring-4 ring-emerald-100" />
                {index < milestones.length - 1 && <span className="min-h-16 w-px flex-1 bg-slate-200" />}
              </div>
              <div className="pb-6">
                <p className="text-xs font-bold text-slate-500">{formatDisplayDate(milestone.date)}</p>
                <h3 className="mt-1 font-extrabold text-uiussc-navy">{milestone.title}</h3>
                <p className="mt-1 text-sm leading-6 text-slate-600">{milestone.description}</p>
              </div>
            </li>
          ))}
        </ol>
      ) : (
        <p className="mt-4 rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">Your journey milestones will appear as activities are recorded.</p>
      )}
    </section>
  )
}
