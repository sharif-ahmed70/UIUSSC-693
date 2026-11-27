import EventDutyManagement from '@/components/event-volunteers/EventDutyManagement'
import MyEventDuties from '@/components/event-volunteers/MyEventDuties'
import { getEventDutyManagementData, getMyEventDuties } from '@/features/event-volunteers/queries'

type StaffEventDutiesPageProps = {
  searchParams: Promise<{ scope?: string }>
}

export default async function StaffEventDutiesPage({ searchParams }: StaffEventDutiesPageProps){
  const { scope } = await searchParams
  const [eventId, departmentId] = scope?.split(':') ?? []
  const [management, own] = await Promise.all([
    getEventDutyManagementData(eventId, departmentId),
    getMyEventDuties(),
  ])

  return (
    <div className="space-y-8">
      <section className="rounded-md bg-uiussc-charcoal p-6 text-white shadow-xl shadow-slate-900/10">
        <p className="text-xs font-bold uppercase tracking-[0.18em] text-uiussc-orange">Event operations</p>
        <h1 className="mt-3 text-3xl font-extrabold">Event volunteer duties</h1>
        <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-300">Assign volunteers within your authorized event and department scope, then track confirmation and completion.</p>
      </section>
      <MyEventDuties duties={own.duties} available={own.available} compact />
      <EventDutyManagement data={management} />
    </div>
  )
}

