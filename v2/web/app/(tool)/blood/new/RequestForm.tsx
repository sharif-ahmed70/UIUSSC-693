'use client'

import { useActionState, useRef, useState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { componentText } from '@/lib/blood/text'
import { createRequest, type FormState } from '../actions'

type Hospital = { id: string; name: string; area: string }

const groups = ['A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-']

// yyyy-mm-ddThh:mm in Dhaka time, for <input type="datetime-local">
function dhakaLocal(offsetMinutes: number) {
  const d = new Date(Date.now() + offsetMinutes * 60_000 + 6 * 3_600_000)
  return d.toISOString().slice(0, 16)
}

const quick = [
  { label: 'Right now', minutes: 30 },
  { label: 'Within 3 hours', minutes: 180 },
  { label: 'Tonight', minutes: -1 },
  { label: 'Tomorrow morning', minutes: -2 },
]

function quickValue(minutes: number) {
  if (minutes >= 0) return dhakaLocal(minutes)
  const today = dhakaLocal(0).slice(0, 10)
  if (minutes === -1) return `${today}T21:00`
  const t = new Date(`${today}T00:00:00Z`)
  t.setUTCDate(t.getUTCDate() + 1)
  return `${t.toISOString().slice(0, 10)}T09:00`
}

export function RequestForm({ hospitals }: { hospitals: Hospital[] }) {
  const [state, action, pending] = useActionState<FormState, FormData>(createRequest, {})
  const [group, setGroup] = useState('')
  const [units, setUnits] = useState(1)
  const when = useRef<HTMLInputElement>(null)

  return (
    <form action={action} className="grid gap-6">
      <fieldset className="grid gap-2">
        <legend className="mb-2 text-sm font-bold">Which blood group did the hospital ask for?</legend>
        <div className="grid grid-cols-4 gap-2">
          {groups.map((g) => (
            <label
              key={g}
              className={`grid min-h-14 cursor-pointer place-items-center rounded-lg border-2 text-xl font-bold tabular ${
                group === g ? 'border-blood bg-blood-soft text-blood' : 'border-line bg-sheet'
              }`}
            >
              <input type="radio" name="blood_group" value={g} required className="sr-only" onChange={() => setGroup(g)} />
              {g}
            </label>
          ))}
        </div>
      </fieldset>

      <Field label="What is needed?">
        <select id="component" name="component" defaultValue="whole_blood" className={inputClass}>
          {Object.entries(componentText).map(([v, l]) => <option key={v} value={v}>{l}</option>)}
        </select>
      </Field>

      <div className="grid gap-2">
        <span className="text-sm font-bold">How many bags?</span>
        <div className="flex items-center gap-3">
          <Button type="button" onClick={() => setUnits((u) => Math.max(1, u - 1))} aria-label="One bag fewer" className="w-12">−</Button>
          <output className="w-10 text-center text-2xl font-bold tabular" aria-live="polite">{units}</output>
          <Button type="button" onClick={() => setUnits((u) => Math.min(10, u + 1))} aria-label="One bag more" className="w-12">+</Button>
          <input type="hidden" name="units" value={units} />
        </div>
      </div>

      <Field label="Hospital" hint="The area is taken from the hospital. If the hospital is not listed, tell the blood team.">
        <select id="hospital_id" name="hospital_id" required defaultValue="" className={inputClass}>
          <option value="" disabled>Choose a hospital</option>
          {hospitals.map((h) => <option key={h.id} value={h.id}>{h.name} ({h.area})</option>)}
        </select>
      </Field>

      <div className="grid gap-2">
        <span className="text-sm font-bold">When is it needed?</span>
        <div className="flex flex-wrap gap-2">
          {quick.map((q) => (
            <button
              key={q.label} type="button"
              className="rounded-full border border-line bg-sheet px-3 py-1.5 text-[15px] hover:border-ink"
              onClick={() => { if (when.current) when.current.value = quickValue(q.minutes) }}
            >
              {q.label}
            </button>
          ))}
        </div>
        <input
          ref={when} id="needed_at" name="needed_at" type="datetime-local" required
          defaultValue={dhakaLocal(180)} className={`${inputClass} tabular`}
        />
      </div>

      <label className="flex gap-3 text-[15px]">
        <input type="checkbox" required className="mt-1 h-5 w-5 shrink-0 accent-[var(--color-blood)]" />
        <span>I will use donor numbers only for this request and will not share them with anyone.</span>
      </label>

      {state.error && <Notice tone="blood">{state.error}</Notice>}
      <Button tone="blood" type="submit" disabled={pending} className="min-h-14 text-lg">
        {pending ? 'Finding donors…' : 'Find donors'}
      </Button>
    </form>
  )
}
