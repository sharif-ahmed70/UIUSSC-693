import Link from 'next/link'
import StatusBadge from '@/components/admin/StatusBadge'
import {
  reviewImpactCorrectionAction,
  startImpactVerificationAction,
  transitionImpactReportingPeriodAction,
} from '@/features/impact/actions'
import type { ImpactQualityDashboard as QualityData } from '@/features/impact/types'
import { formatDisplayDateTime, formatEventDate } from '@/lib/date'

export default function ImpactQualityDashboard({ data }: { data: QualityData }){
  const ready = data.issues.missingImpactRecords === 0 && data.issues.unverifiedRecords === 0 && data.issues.pendingCorrections === 0

  return (
    <div className="space-y-8">
      <section className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4" aria-label="Impact data quality summary">
        <Metric label="Completed events" value={data.overview.totalEvents} />
        <Metric label="Trusted records" value={data.overview.completeImpactRecords} />
        <Metric label="Data completeness" value={`${data.overview.dataCompletionPercentage}%`} />
        <Metric label="Annual readiness" value={`${data.overview.readinessPercentage}%`} />
      </section>

      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-start lg:justify-between">
          <div>
            <p className="text-xs font-bold uppercase text-slate-500">Reporting period {data.year}</p>
            <div className="mt-2 flex items-center gap-3"><h2 className="text-xl font-extrabold text-uiussc-charcoal">Annual reporting readiness</h2><StatusBadge status={data.period.status} /></div>
            <p className="mt-2 text-sm text-slate-600">{ready ? 'All eligible events have trusted impact records and no pending corrections.' : 'Resolve every missing record, verification item, and pending correction before review or finalization.'}</p>
          </div>
          <div className="grid grid-cols-3 gap-3 text-center">
            <Issue label="Missing" value={data.issues.missingImpactRecords} />
            <Issue label="Unverified" value={data.issues.unverifiedRecords} />
            <Issue label="Corrections" value={data.issues.pendingCorrections} />
          </div>
        </div>
        {data.canVerify && data.period.status !== 'finalized' && <PeriodControls year={data.year} status={data.period.status} ready={ready} />}
      </section>

      <section className="space-y-4">
        <SectionHeading title="Missing impact records" description="Completed events that do not yet have an internal impact record." count={data.missingEvents.length} />
        {data.missingEvents.length === 0 ? <Empty message="No completed event is missing an impact record." /> : <div className="grid gap-3 lg:grid-cols-2">{data.missingEvents.map((event) => <article key={event.eventId} className="rounded-md border border-amber-200 bg-amber-50 p-4"><div className="flex items-start justify-between gap-3"><div><h3 className="font-extrabold text-uiussc-charcoal">{event.eventName}</h3><p className="mt-1 text-sm text-amber-900">{formatEventDate(event.eventDate)} | {event.responsibleDepartment}</p></div><Link href="/admin/impact" className={linkClass}>Add record</Link></div></article>)}</div>}
      </section>

      <section className="space-y-4">
        <SectionHeading title="Verification queue" description="Submitted records and records requiring reviewer action." count={data.verificationQueue.length} />
        {data.verificationQueue.length === 0 ? <Empty message="The verification queue is clear." /> : <div className="grid gap-3 lg:grid-cols-2">{data.verificationQueue.map((item) => <article key={item.impactRecordId} className="rounded-md border border-slate-200 bg-white p-4 shadow-sm"><div className="flex items-start justify-between gap-3"><div><h3 className="font-extrabold text-uiussc-charcoal">{item.eventName}</h3><p className="mt-1 text-sm text-slate-500">{formatEventDate(item.eventDate)} | Submitted by {item.submittedBy ?? 'Not available'}</p></div><StatusBadge status={item.status} /></div><div className="mt-4 flex items-center justify-between rounded-md bg-slate-50 p-3"><span className="text-sm font-bold text-slate-600">Completeness</span><span className={`text-sm font-extrabold ${item.requiredComplete ? 'text-emerald-700' : 'text-red-700'}`}>{item.completenessScore}%</span></div><div className="mt-4 flex flex-wrap gap-2"><Link href={`/admin/impact/events/${item.eventId}`} className={linkClass}>Review details</Link>{data.canVerify && item.status === 'submitted' && <form action={startImpactVerificationAction}><input type="hidden" name="impactRecordId" value={item.impactRecordId} /><button type="submit" className={buttonClass}>Start review</button></form>}</div></article>)}</div>}
      </section>

      <section className="space-y-4">
        <SectionHeading title="Correction governance" description="Independent review of proposed changes to verified or published records." count={data.correctionRequests.length} />
        {data.correctionRequests.length === 0 ? <Empty message="No correction requests have been recorded." /> : <div className="space-y-3">{data.correctionRequests.map((request) => <article key={request.id} className="rounded-md border border-slate-200 bg-white p-4 shadow-sm"><div className="flex flex-wrap items-start justify-between gap-3"><div><h3 className="font-extrabold text-uiussc-charcoal">{request.eventName}</h3><p className="mt-1 text-sm text-slate-500">Requested by {request.requestedBy} on {formatDisplayDateTime(request.createdAt)}</p></div><StatusBadge status={request.status} /></div><p className="mt-3 rounded-md bg-slate-50 p-3 text-sm text-slate-700">{request.reason}</p>{data.canVerify && request.status === 'pending' && <CorrectionReview requestId={request.id} />}{request.reviewReason && <p className="mt-3 text-sm text-slate-600">Review note: {request.reviewReason}</p>}</article>)}</div>}
      </section>
    </div>
  )
}

function PeriodControls({ year, status, ready }: { year: number; status: 'draft' | 'reviewed' | 'finalized'; ready: boolean }){
  const next = status === 'draft' ? 'reviewed' : 'finalized'
  return <form action={transitionImpactReportingPeriodAction} className="mt-5 flex flex-col gap-3 border-t border-slate-100 pt-5 sm:flex-row"><input type="hidden" name="year" value={year} /><input type="hidden" name="status" value={next} /><input name="reason" required minLength={5} placeholder={`${next === 'reviewed' ? 'Review' : 'Finalization'} reason`} aria-label="Reporting period transition reason" className={inputClass} /><button type="submit" disabled={!ready} className={buttonClass + ' disabled:cursor-not-allowed disabled:opacity-50'}>{next === 'reviewed' ? 'Mark period reviewed' : 'Finalize reporting period'}</button></form>
}

function CorrectionReview({ requestId }: { requestId: string }){
  return <form action={reviewImpactCorrectionAction} className="mt-4 grid gap-3 sm:grid-cols-[1fr_auto_auto]"><input type="hidden" name="requestId" value={requestId} /><input name="reason" required minLength={5} placeholder="Independent review reason" aria-label="Correction review reason" className={inputClass} /><button type="submit" name="decision" value="approved" className={buttonClass}>Approve</button><button type="submit" name="decision" value="rejected" className="min-h-10 rounded-md border border-red-200 px-4 text-sm font-extrabold text-red-700 hover:bg-red-50 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-red-200">Reject</button></form>
}

function Metric({ label, value }: { label: string; value: number | string }){ return <div className="rounded-md border border-slate-200 bg-white p-4 shadow-sm"><p className="text-xs font-bold uppercase text-slate-500">{label}</p><p className="mt-2 text-2xl font-extrabold text-uiussc-charcoal">{value}</p></div> }
function Issue({ label, value }: { label: string; value: number }){ return <div><p className="text-xl font-extrabold text-uiussc-charcoal">{value}</p><p className="text-xs font-bold text-slate-500">{label}</p></div> }
function Empty({ message }: { message: string }){ return <div className="rounded-md border border-dashed border-slate-300 bg-slate-50 p-6 text-center text-sm font-semibold text-slate-600">{message}</div> }
function SectionHeading({ title, description, count }: { title: string; description: string; count: number }){ return <div className="flex items-end justify-between gap-4"><div><h2 className="text-xl font-extrabold text-uiussc-charcoal">{title}</h2><p className="mt-1 text-sm text-slate-600">{description}</p></div><span className="rounded-md bg-slate-100 px-3 py-1 text-sm font-extrabold text-slate-700">{count}</span></div> }

const inputClass = 'min-h-10 min-w-0 flex-1 rounded-md border border-slate-200 bg-white px-3 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const buttonClass = 'min-h-10 rounded-md bg-uiussc-charcoal px-4 text-sm font-extrabold text-white hover:bg-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const linkClass = 'inline-flex min-h-10 items-center rounded-md border border-slate-200 bg-white px-3 text-sm font-extrabold text-uiussc-charcoal hover:border-uiussc-orange hover:text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
