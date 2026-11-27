import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import EmptyAdminState from '@/components/admin/EmptyAdminState'
import ImpactCorrectionRequestForm from '@/components/impact/ImpactCorrectionRequestForm'
import ImpactRecordCard from '@/components/impact/ImpactRecordCard'
import ImpactRecordForm from '@/components/impact/ImpactRecordForm'
import { getImpactManagementData } from '@/features/impact/queries'

export default async function ImpactManagementPage(){
  const data = await getImpactManagementData()
  if(!data) notFound()

  const drafts = data.records.filter((record) => ['draft', 'rejected', 'correction_required'].includes(record.status))
  const submitted = data.records.filter((record) => record.status === 'submitted' || record.status === 'under_review')
  const verified = data.records.filter((record) => record.status === 'verified' || record.status === 'published')

  return (
    <div className="space-y-8">
      <div className="flex flex-col gap-4 xl:flex-row xl:items-start xl:justify-between"><AdminHeader eyebrow="Impact Analytics" title="Event Impact Management" description="Capture measurable outcomes, verify evidence-ready records, and maintain a trusted impact data foundation." /><div className="flex flex-wrap gap-2"><Link href="/admin/impact/quality" className="inline-flex min-h-11 items-center rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white hover:bg-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Data quality</Link><Link href="/admin/impact/dashboard" className="inline-flex min-h-11 items-center rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white hover:bg-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Analytics dashboard</Link><Link href="/admin/impact/advisor-summary" className="inline-flex min-h-11 items-center rounded-md border border-slate-200 bg-white px-4 py-2 text-sm font-extrabold text-uiussc-charcoal hover:border-uiussc-orange hover:text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Advisor summary</Link></div></div>

      <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4" aria-label="Impact workflow summary">
        <Summary label="Needs impact update" value={data.eventsNeedingImpact.length} />
        <Summary label="Draft records" value={drafts.length} />
        <Summary label="Pending verification" value={submitted.length} />
        <Summary label="Verified or published" value={verified.length} />
      </section>

      {data.canManage && data.eventsNeedingImpact.length > 0 && <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><div className="mb-5"><h2 className="text-xl font-extrabold text-uiussc-charcoal">Event Impact Entry</h2><p className="mt-1 text-sm text-slate-600">Create one measurable impact record for a completed club activity.</p></div><ImpactRecordForm events={data.eventsNeedingImpact} categories={data.categories} sdgs={data.sdgs} /></section>}

      <RecordSection title="Draft Impact Records" description="Editable records that have not entered verification." empty="No draft impact records." records={drafts} data={data} editable />
      <RecordSection title="Pending Verification" description="Submitted records awaiting an authorized reviewer." empty="No impact records are awaiting verification." records={submitted} data={data} />
      <RecordSection title="Verified Impact Records" description="Verified and published impact outcomes are immutable through ordinary editing." empty="No impact records have been verified yet." records={verified} data={data} />
    </div>
  )
}

function RecordSection({ title, description, empty, records, data, editable = false }: { title: string; description: string; empty: string; records: ReturnType<typeof recordsOf>; data: NonNullable<Awaited<ReturnType<typeof getImpactManagementData>>>; editable?: boolean }){
  return (
    <section className="space-y-4">
      <div><h2 className="text-xl font-extrabold text-uiussc-charcoal">{title}</h2><p className="mt-1 text-sm text-slate-600">{description}</p></div>
      {records.length === 0 ? <EmptyAdminState message={empty} /> : <div className="grid gap-4 xl:grid-cols-2">{records.map((record) => <div key={record.id} className="space-y-3"><ImpactRecordCard record={record} canManage={data.canManage} canVerify={data.canVerify} />{editable && data.canManage && <details className="rounded-md border border-slate-200 bg-white p-4"><summary className="cursor-pointer text-sm font-extrabold text-uiussc-charcoal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Edit draft details</summary><div className="mt-5"><ImpactRecordForm events={[{ id: record.eventId, title: record.eventTitle, eventDate: record.eventDate }]} categories={data.categories} sdgs={data.sdgs} record={record} /></div></details>}{(record.status === 'verified' || record.status === 'published') && data.canManage && <details className="rounded-md border border-amber-200 bg-amber-50/40 p-4"><summary className="cursor-pointer text-sm font-extrabold text-uiussc-charcoal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Request audited correction</summary><div className="mt-5"><ImpactCorrectionRequestForm record={record} /></div></details>}</div>)}</div>}
    </section>
  )
}

function Summary({ label, value }: { label: string; value: number }){
  return <div className="rounded-md border border-slate-200 bg-white p-4 shadow-sm"><p className="text-xs font-bold uppercase text-slate-500">{label}</p><p className="mt-2 text-3xl font-extrabold text-uiussc-charcoal">{value}</p></div>
}

function recordsOf(){ return [] as NonNullable<Awaited<ReturnType<typeof getImpactManagementData>>>['records'] }




