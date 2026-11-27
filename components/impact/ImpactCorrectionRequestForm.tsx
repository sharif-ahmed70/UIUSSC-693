'use client'

import { useActionState } from 'react'
import { createImpactCorrectionRequestAction } from '@/features/impact/actions'
import type { ImpactActionState, ImpactRecord } from '@/features/impact/types'

const initialState: ImpactActionState = { status: 'idle' }

export default function ImpactCorrectionRequestForm({ record }: { record: ImpactRecord }){
  const [state, action, pending] = useActionState(createImpactCorrectionRequestAction, initialState)

  return (
    <form action={action} className="space-y-4">
      <input type="hidden" name="impactRecordId" value={record.id} />
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <NumberField name="participantCount" label="Participants" value={record.participantCount} />
        <NumberField name="volunteerCount" label="Volunteers" value={record.volunteerCount} />
        <NumberField name="volunteerHours" label="Volunteer hours" value={record.volunteerHours} step="0.25" />
        <NumberField name="beneficiaryCount" label="Total beneficiaries" value={record.beneficiaryCount} />
        <NumberField name="directBeneficiaryCount" label="Direct beneficiaries" value={record.directBeneficiaryCount} />
        <NumberField name="indirectBeneficiaryCount" label="Indirect beneficiaries" value={record.indirectBeneficiaryCount} />
        <NumberField name="budgetUsed" label="Budget used" value={record.budgetUsed} step="0.01" />
        <NumberField name="donationAmount" label="Donation amount" value={record.donationAmount} step="0.01" />
      </div>
      <TextArea name="impactSummary" label="Impact summary" value={record.impactSummary ?? ''} required />
      <div className="grid gap-4 lg:grid-cols-2">
        <TextArea name="successNotes" label="Success notes" value={record.successNotes ?? ''} />
        <TextArea name="challenges" label="Challenges" value={record.challenges ?? ''} />
      </div>
      <TextArea name="reason" label="Correction reason" value="" required minLength={5} />
      {state.message && <p role="status" className={`rounded-md border p-3 text-sm font-semibold ${state.status === 'error' ? 'border-red-200 bg-red-50 text-red-800' : 'border-emerald-200 bg-emerald-50 text-emerald-800'}`}>{state.message}</p>}
      <button type="submit" disabled={pending} className="min-h-11 rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white hover:bg-uiussc-orange disabled:cursor-not-allowed disabled:opacity-60 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">
        {pending ? 'Submitting...' : 'Request audited correction'}
      </button>
    </form>
  )
}

function NumberField({ name, label, value, step = '1' }: { name: string; label: string; value: number; step?: string }){
  return <label className="grid gap-1.5 text-sm font-bold text-uiussc-charcoal">{label}<input name={name} type="number" min="0" step={step} defaultValue={value} required className={inputClass} /></label>
}

function TextArea({ name, label, value, required = false, minLength }: { name: string; label: string; value: string; required?: boolean; minLength?: number }){
  return <label className="grid gap-1.5 text-sm font-bold text-uiussc-charcoal">{label}<textarea name={name} defaultValue={value} required={required} minLength={minLength} rows={3} className={inputClass} /></label>
}

const inputClass = 'w-full rounded-md border border-slate-200 bg-white px-3 py-2 text-sm text-uiussc-charcoal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
