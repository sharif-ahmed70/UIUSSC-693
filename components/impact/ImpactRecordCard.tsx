import StatusBadge from '@/components/admin/StatusBadge'
import { formatDisplayDateTime, formatEventDate } from '@/lib/date'
import {
  publishImpactRecordAction,
  rejectImpactRecordAction,
  reopenImpactRecordAction,
  requestImpactRevisionAction,
  startImpactVerificationAction,
  submitImpactRecordAction,
  verifyImpactRecordAction,
} from '@/features/impact/actions'
import type { ImpactRecord } from '@/features/impact/types'

type Props = {
  record: ImpactRecord
  canManage: boolean
  canVerify: boolean
}

export default function ImpactRecordCard({ record, canManage, canVerify }: Props){
  return (
    <article className="flex h-full flex-col rounded-md border border-slate-200 bg-white p-5 shadow-sm">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h3 className="text-lg font-extrabold text-uiussc-charcoal">{record.eventTitle}</h3>
          <p className="mt-1 text-sm text-slate-500">{formatEventDate(record.eventDate)} | Updated {formatDisplayDateTime(record.updatedAt)}</p>
        </div>
        <StatusBadge status={record.status} />
      </div>
      <dl className="mt-4 grid grid-cols-2 gap-3 text-sm sm:grid-cols-4">
        <Metric label="Participants" value={record.participantCount} />
        <Metric label="Volunteers" value={record.volunteerCount} />
        <Metric label="Hours" value={record.volunteerHours} />
        <Metric label="Beneficiaries" value={record.beneficiaryCount} />
      </dl>
      {record.impactSummary && <p className="mt-4 line-clamp-3 text-sm leading-6 text-slate-600">{record.impactSummary}</p>}
      {record.rejectionReason && <p className="mt-4 rounded-md border border-red-200 bg-red-50 p-3 text-sm font-semibold text-red-800">Review note: {record.rejectionReason}</p>}
      <div className="mt-auto flex flex-wrap gap-2 pt-5">
        {record.status === 'draft' && canManage && <ActionButton action={submitImpactRecordAction} id={record.id} label="Submit for verification" />}
        {record.status === 'submitted' && canVerify && <ActionButton action={startImpactVerificationAction} id={record.id} label="Start review" />}
        {record.status === 'under_review' && canVerify && <>
          <ActionButton action={verifyImpactRecordAction} id={record.id} label="Verify" tone="green" />
          <ReasonAction action={requestImpactRevisionAction} id={record.id} label="Request correction" />
          <ReasonAction action={rejectImpactRecordAction} id={record.id} label="Reject" tone="red" />
        </>}
        {(record.status === 'rejected' || record.status === 'correction_required') && canManage && <ActionButton action={reopenImpactRecordAction} id={record.id} label="Reopen draft" />}
        {record.status === 'verified' && canVerify && <ActionButton action={publishImpactRecordAction} id={record.id} label="Publish" tone="green" />}
      </div>
    </article>
  )
}

function Metric({ label, value }: { label: string; value: number }){
  return <div><dt className="text-xs font-bold uppercase text-slate-500">{label}</dt><dd className="mt-1 text-lg font-extrabold text-uiussc-charcoal">{value.toLocaleString()}</dd></div>
}

function ReasonAction({ action, id, label, tone = 'amber' }: { action: (formData: FormData) => Promise<void>; id: string; label: string; tone?: 'amber' | 'red' }){
  const classes = tone === 'red'
    ? 'border-red-200 text-red-700 hover:bg-red-50 focus-visible:ring-red-200'
    : 'border-amber-200 text-amber-800 hover:bg-amber-50 focus-visible:ring-amber-200'
  return <form action={action} className="flex min-w-full gap-2 sm:min-w-0 sm:flex-1"><input type="hidden" name="impactRecordId" value={id} /><input name="reason" required minLength={5} placeholder={label + ' reason'} aria-label={label + ' reason'} className="min-h-10 min-w-0 flex-1 rounded-md border border-slate-200 px-3 text-sm focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20" /><button type="submit" className={'min-h-10 rounded-md border px-3 text-sm font-extrabold focus-visible:outline-none focus-visible:ring-4 ' + classes}>{label}</button></form>
}

function ActionButton({ action, id, label, tone = 'navy' }: { action: (formData: FormData) => Promise<void>; id: string; label: string; tone?: 'navy' | 'green' }){
  const classes = tone === 'green'
    ? 'bg-emerald-700 hover:bg-emerald-800 focus-visible:ring-emerald-200'
    : 'bg-uiussc-charcoal hover:bg-uiussc-orange focus-visible:ring-uiussc-orange/20'
  return <form action={action}><input type="hidden" name="impactRecordId" value={id} /><button type="submit" className={'min-h-10 rounded-md px-4 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 ' + classes}>{label}</button></form>
}
