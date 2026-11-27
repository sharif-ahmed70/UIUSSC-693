'use client'

import { useActionState } from 'react'
import { saveImpactRecordAction } from '@/features/impact/actions'
import type { ImpactEventOption, ImpactOption, ImpactRecord } from '@/features/impact/types'

type Props = {
  events: ImpactEventOption[]
  categories: ImpactOption[]
  sdgs: Array<ImpactOption & { goalNumber: number }>
  record?: ImpactRecord
}

const initialState = { status: 'idle' as const }
const inputClass = 'min-h-11 w-full rounded-md border border-slate-200 bg-white px-3 py-2 text-sm text-uiussc-charcoal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'

export default function ImpactRecordForm({ events, categories, sdgs, record }: Props){
  const [state, formAction, pending] = useActionState(saveImpactRecordAction, initialState)
  const selectedCategories = new Set(record?.categoryIds ?? [])
  const selectedSdgs = new Set(record?.sdgIds ?? [])

  return (
    <form action={formAction} className="space-y-5">
      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">
        Event <span className="text-red-600">*</span>
        <select name="eventId" required defaultValue={record?.eventId ?? ''} disabled={Boolean(record)} className={inputClass}>
          <option value="">Select an event</option>
          {events.map((event) => <option key={event.id} value={event.id}>{event.title} ({event.eventDate})</option>)}
        </select>
        {record && <input type="hidden" name="eventId" value={record.eventId} />}
      </label>

      <fieldset className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        <legend className="sr-only">Participation and outcome metrics</legend>
        <NumberField name="participantCount" label="Participants" value={record?.participantCount} />
        <NumberField name="volunteerCount" label="Volunteers" value={record?.volunteerCount} />
        <NumberField name="volunteerHours" label="Volunteer hours" value={record?.volunteerHours} step="0.25" />
        <NumberField name="beneficiaryCount" label="Total beneficiaries" value={record?.beneficiaryCount} />
        <NumberField name="directBeneficiaryCount" label="Direct beneficiaries" value={record?.directBeneficiaryCount} />
        <NumberField name="indirectBeneficiaryCount" label="Indirect beneficiaries" value={record?.indirectBeneficiaryCount} />
        <NumberField name="budgetUsed" label="Budget used (BDT)" value={record?.budgetUsed} step="0.01" />
        <NumberField name="donationAmount" label="Donation amount (BDT)" value={record?.donationAmount} step="0.01" />
      </fieldset>

      <div className="grid gap-5 lg:grid-cols-2">
        <ChoiceGroup legend="Impact categories" name="categoryIds" options={categories} selected={selectedCategories} />
        <ChoiceGroup legend="SDG contribution" name="sdgIds" options={sdgs.map((sdg) => ({ id: sdg.id, name: `SDG ${sdg.goalNumber}: ${sdg.name}` }))} selected={selectedSdgs} />
      </div>

      <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Impact summary <span className="text-red-600">*</span><textarea name="impactSummary" required minLength={10} rows={4} defaultValue={record?.impactSummary ?? ''} className={inputClass} /></label>
      <div className="grid gap-4 lg:grid-cols-2">
        <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Success notes<textarea name="successNotes" rows={3} defaultValue={record?.successNotes ?? ''} className={inputClass} /></label>
        <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Challenges<textarea name="challenges" rows={3} defaultValue={record?.challenges ?? ''} className={inputClass} /></label>
      </div>

      <div className="flex flex-wrap items-center gap-3">
        <button type="submit" disabled={pending || events.length === 0} className="min-h-11 rounded-md bg-uiussc-charcoal px-5 py-2 text-sm font-extrabold text-white transition hover:bg-uiussc-orange disabled:cursor-not-allowed disabled:opacity-60 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">
          {pending ? 'Saving...' : record ? 'Update draft' : 'Save impact draft'}
        </button>
        {state.message && <p role="status" className={`text-sm font-bold ${state.status === 'error' ? 'text-red-700' : 'text-emerald-700'}`}>{state.message}</p>}
      </div>
    </form>
  )
}

function NumberField({ name, label, value = 0, step = '1' }: { name: string; label: string; value?: number; step?: string }){
  return <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">{label}<input type="number" name={name} min="0" step={step} required defaultValue={value} className={inputClass} /></label>
}

function ChoiceGroup({ legend, name, options, selected }: { legend: string; name: string; options: ImpactOption[]; selected: Set<string> }){
  return (
    <fieldset className="rounded-md border border-slate-200 p-4">
      <legend className="px-1 text-sm font-extrabold text-uiussc-charcoal">{legend}</legend>
      <div className="mt-2 grid gap-2 sm:grid-cols-2">
        {options.map((option) => <label key={option.id} className="flex min-h-10 items-center gap-2 text-sm text-slate-700"><input type="checkbox" name={name} value={option.id} defaultChecked={selected.has(option.id)} className="size-4 accent-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20" />{option.name}</label>)}
      </div>
    </fieldset>
  )
}

