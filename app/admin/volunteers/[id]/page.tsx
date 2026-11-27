import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminActionForm from '@/components/admin/AdminActionForm'
import AdminHeader from '@/components/admin/AdminHeader'
import ClubPositionHistoryTimeline from '@/components/admin/ClubPositionHistoryTimeline'
import StatusBadge from '@/components/admin/StatusBadge'
import { approveVolunteerAction, rejectVolunteerAction, restoreVolunteerAction, suspendVolunteerAction } from '@/features/admin/actions/volunteerActions'
import { getClubPositionHistory } from '@/features/admin/queries/getClubPositionHistory'
import { getVolunteer } from '@/features/admin/queries/getVolunteer'
import { formatPlatformRole } from '@/lib/formatters'

type PageProps = { params: Promise<{ id: string }> }

export default async function VolunteerDetailPage({ params }: PageProps){
  const { id } = await params
  const [data, positionHistory] = await Promise.all([getVolunteer(id), getClubPositionHistory(id)])
  if (!data.profile) notFound()
  const setupLabel = data.profile.account_status === 'approved' ? 'Set up staff access' : 'Approve and set up'

  return (
    <div>
      <AdminHeader title={data.profile.full_name} description="Volunteer verification, status, department access, and role overview." />
      <section className="grid gap-5 xl:grid-cols-[1fr_20rem]">
        <div className="space-y-5">
          <div className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
            <div className="mb-4 flex flex-wrap gap-2">
              <StatusBadge status={data.profile.account_status} />
              <StatusBadge status={data.profile.onboarding_status} />
            </div>
            <dl className="grid gap-3 text-sm md:grid-cols-2">
              <Info label="Email" value={data.profile.email} />
              <Info label="Student ID" value={data.profile.student_id ?? 'Not provided'} />
              <Info label="Phone" value={data.profile.phone ?? 'Not provided'} />
              <Info label="Academic department" value={data.profile.academic_department ?? 'Not provided'} />
              <Info label="Trimester" value={data.profile.trimester ?? 'Not provided'} />
              <Info label="Blood group" value={data.profile.blood_group ?? 'Not provided'} />
            </dl>
            <div className="mt-5">
              <Link href={`/admin/volunteers/${data.profile.id}/setup`} className="inline-flex min-h-10 items-center rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white transition hover:bg-[#e85d00] focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">
                {setupLabel}
              </Link>              <Link href={`/admin/volunteers/${data.profile.id}/performance`} className="ml-3 inline-flex min-h-10 items-center rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white transition hover:bg-slate-800 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">
                Performance foundation
              </Link>
            </div>
          </div>
          <ClubPositionHistoryTimeline profileId={data.profile.id} currentPosition={positionHistory.currentPosition} history={positionHistory.history} compact />
          <Panel title="Department memberships" items={data.memberships.map((item) => `${item.club_departments?.name ?? 'Department'} - ${item.department_role.replaceAll('_', ' ')} - ${item.membership_status.replaceAll('_', ' ')}${item.is_primary ? ' - primary' : ''}`)} />
          <Panel title="Platform roles" items={data.roles.map((item) => `${formatPlatformRole(item.role)} - ${item.status.replaceAll('_', ' ')}`)} />
          <Panel title="Volunteer status history" items={data.statusHistory.map((item) => `${item.previous_status ?? 'new'} -> ${item.new_status}${item.reason ? ` - ${item.reason}` : ''}`)} />
          <Panel title="Membership history" items={data.membershipHistory.map((item) => `${item.previous_status ?? 'new'} -> ${item.new_status}`)} />
        </div>
        <div className="space-y-4">
          <section className="rounded-md border border-slate-200 bg-white p-4 shadow-lg shadow-slate-900/5">
            <h2 className="font-extrabold text-uiussc-charcoal">Guided setup</h2>
            <p className="mt-2 text-sm leading-6 text-slate-600">Use staff setup for normal approval, position, website access, and department responsibility.</p>
            <Link href={`/admin/volunteers/${data.profile.id}/setup`} className="mt-3 inline-flex rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white transition hover:bg-[#e85d00]">{setupLabel}</Link>
          </section>
          <details className="rounded-md border border-slate-200 bg-white p-4 shadow-lg shadow-slate-900/5">
            <summary className="cursor-pointer font-extrabold text-uiussc-charcoal">More actions</summary>
            <div className="mt-4 grid gap-4">
              <AdminActionForm action={approveVolunteerAction} id={data.profile.id} submitLabel="Approve volunteer only" fields={<ReasonField optional />} />
              <AdminActionForm action={rejectVolunteerAction} id={data.profile.id} submitLabel="Reject volunteer" danger fields={<ReasonField />} />
              <AdminActionForm action={suspendVolunteerAction} id={data.profile.id} submitLabel="Suspend volunteer" danger fields={<ReasonField />} />
              <AdminActionForm action={restoreVolunteerAction} id={data.profile.id} submitLabel="Restore volunteer" fields={<ReasonField />} />
            </div>
          </details>
        </div>
      </section>
    </div>
  )
}

function Info({ label, value }: { label: string; value: string }){
  return <div><dt className="font-bold text-slate-500">{label}</dt><dd className="mt-1 break-words text-slate-800">{value}</dd></div>
}

function ReasonField({ optional }: { optional?: boolean }){
  return (
    <label className="grid gap-2 text-sm font-bold text-slate-700">
      Reason {optional && <span className="font-normal text-slate-500">(optional)</span>}
      <textarea name="reason" className="min-h-24 rounded-md border border-slate-200 p-3" required={!optional} />
    </label>
  )
}

function Panel({ title, items }: { title: string; items: string[] }){
  return (
    <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
      <h2 className="text-xl font-extrabold text-uiussc-charcoal">{title}</h2>
      <div className="mt-4 grid gap-2">
        {items.length === 0 ? <p className="text-sm text-slate-500">No records found.</p> : items.map((item) => <div key={item} className="rounded-md border border-slate-200 px-3 py-2 text-sm text-slate-700">{item}</div>)}
      </div>
    </section>
  )
}
