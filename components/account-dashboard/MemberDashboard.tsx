import CommunityContent from './CommunityContent'
import MemberActivityHistory from './MemberActivityHistory'
import MemberActivitySummary from './MemberActivitySummary'
import MemberBloodSupportCard from './MemberBloodSupportCard'
import MemberJourney from './MemberJourney'
import MemberNotifications from './MemberNotifications'
import MemberProfileCard, { type MemberIdentity } from './MemberProfileCard'
import MemberUpcomingEvents from './MemberUpcomingEvents'
import type { MemberDashboardData } from '@/features/account-dashboard/types'
import MyEventDuties from '@/components/event-volunteers/MyEventDuties'

export default function MemberDashboard({ member, data }: { member: MemberIdentity; data: MemberDashboardData }){
  return (
    <main className="bg-uiussc-ivory py-8 sm:py-10">
      <div className="mx-auto max-w-6xl space-y-10 px-4 sm:px-6">
        <MemberProfileCard member={member} />
        <MemberActivitySummary summary={data.activitySummary} />
        <MemberUpcomingEvents events={data.events} registrationStatusByEventId={data.registrationStatusByEventId} />
        <MyEventDuties duties={data.eventDuties} available={data.eventDutiesAvailable} />
        <MemberActivityHistory participation={data.participation} attendance={data.attendance} available={data.historyAvailable} />

        <div className="grid gap-8 lg:grid-cols-2">
          <MemberJourney milestones={data.journey} />
          <MemberNotifications notifications={data.notifications} available={data.notificationsAvailable} />
        </div>

        <MemberBloodSupportCard />

        {!data.contentAvailable && (
          <p className="rounded-md border border-amber-200 bg-amber-50 p-4 text-sm font-semibold text-amber-900" role="status">Some club updates are temporarily unavailable.</p>
        )}
        <CommunityContent data={data} showEvents={false} />
      </div>
    </main>
  )
}
