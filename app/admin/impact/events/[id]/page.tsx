import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import StatusBadge from '@/components/admin/StatusBadge'
import { getImpactEventAnalytics } from '@/features/impact/analytics-queries'
import { formatDisplayDateTime, formatEventDate } from '@/lib/date'

type Props = { params: Promise<{ id: string }> }

export default async function ImpactEventDetailPage({ params }: Props){
  const { id } = await params
  const detail = await getImpactEventAnalytics(id)
  if(!detail) notFound()
  return (
    <div className="space-y-6">
      <Link href="/admin/impact/dashboard" className="inline-flex min-h-10 items-center text-sm font-extrabold text-uiussc-orange hover:underline focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Back to impact dashboard</Link>
      <div className="flex flex-wrap items-start justify-between gap-4"><AdminHeader eyebrow="Event Impact" title={detail.event.name} description={`${formatEventDate(detail.event.date)} · ${detail.event.location}`} /><StatusBadge status={detail.impact.status} /></div>
      <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4"><Metric label="Volunteers involved" value={detail.impact.volunteers} /><Metric label="Volunteer hours" value={detail.impact.volunteerHours} /><Metric label="Beneficiaries reached" value={detail.impact.beneficiaries} /><Metric label="Budget used" value={`BDT ${detail.impact.budgetUsed.toLocaleString()}`} /></section>
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><h2 className="text-xl font-extrabold text-uiussc-charcoal">Impact Description</h2><p className="mt-4 whitespace-pre-wrap leading-7 text-slate-600">{detail.impact.summary ?? 'No impact description recorded.'}</p>{detail.impact.successNotes && <div className="mt-5"><h3 className="font-extrabold text-uiussc-charcoal">Success notes</h3><p className="mt-2 text-slate-600">{detail.impact.successNotes}</p></div>}{detail.impact.challenges && <div className="mt-5"><h3 className="font-extrabold text-uiussc-charcoal">Challenges</h3><p className="mt-2 text-slate-600">{detail.impact.challenges}</p></div>}<p className="mt-5 text-xs text-slate-500">Last updated {formatDisplayDateTime(detail.impact.updatedAt)}</p></section>
      <div className="grid gap-6 lg:grid-cols-2"><TagSection title="Impact Categories" items={detail.categories.map((category) => category.name)} /><TagSection title="SDG Contribution" items={detail.sdgs.map((sdg) => `SDG ${sdg.goalNumber}: ${sdg.name}`)} /></div>
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><h2 className="text-xl font-extrabold text-uiussc-charcoal">Department Contribution</h2>{detail.departmentContribution.length === 0 ? <p className="mt-4 text-sm text-slate-600">No operational contribution data is available.</p> : <div className="mt-4 overflow-x-auto"><table className="w-full min-w-[620px] text-left text-sm"><thead className="border-b border-slate-200 text-xs uppercase text-slate-500"><tr><th className="py-3">Department</th><th>Volunteers</th><th>Attendance</th><th>Duties</th><th>Total hours</th><th>Tasks</th></tr></thead><tbody className="divide-y divide-slate-100">{detail.departmentContribution.map((row) => <tr key={row.departmentId}><td className="py-3 font-extrabold text-uiussc-charcoal">{row.departmentName}</td><td>{row.volunteerCount}</td><td>{row.attendanceHours}</td><td>{row.dutyHours}</td><td>{row.volunteerHours}</td><td>{row.completedTasks}</td></tr>)}</tbody></table></div>}</section>
    </div>
  )
}

function Metric({ label, value }: { label: string; value: number | string }){ return <article className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><p className="text-xs font-bold uppercase text-slate-500">{label}</p><p className="mt-2 text-2xl font-extrabold text-uiussc-charcoal">{typeof value === 'number' ? value.toLocaleString() : value}</p></article> }
function TagSection({ title, items }: { title: string; items: string[] }){ return <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><h2 className="text-xl font-extrabold text-uiussc-charcoal">{title}</h2><div className="mt-4 flex flex-wrap gap-2">{items.length === 0 ? <p className="text-sm text-slate-600">No mappings recorded.</p> : items.map((item) => <span key={item} className="rounded-md border border-emerald-200 bg-emerald-50 px-3 py-2 text-sm font-bold text-emerald-800">{item}</span>)}</div></section> }

