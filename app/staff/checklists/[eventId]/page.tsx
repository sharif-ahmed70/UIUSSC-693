import { notFound } from 'next/navigation'
import ChecklistProgressDashboard from '@/components/event-checklists/ChecklistProgressDashboard'
import EventChecklistOverview from '@/components/event-checklists/EventChecklistOverview'
import ResponsibilityAcceptancePanel from '@/components/event-checklists/ResponsibilityAcceptancePanel'
import { getEventChecklist } from '@/features/event-checklists/queries'
import { getChecklistProgress } from '@/features/event-execution/queries'
import { getEventResponsibilities } from '@/features/event-responsibilities/queries'

export default async function StaffEventChecklistPage({ params }: { params: Promise<{ eventId: string }> }){
  const { eventId } = await params
  const [checklist, progress, responsibilities] = await Promise.all([getEventChecklist(eventId), getChecklistProgress(eventId), getEventResponsibilities(eventId)])
  if (!checklist) notFound()
  return (
    <div className="space-y-6">
      <EventChecklistOverview checklist={checklist} />
      <ResponsibilityAcceptancePanel eventId={eventId} responsibilities={responsibilities} />
      {progress && <ChecklistProgressDashboard progress={progress} />}
    </div>
  )
}
