'use client'

import { useActionState, useState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { phoneLocal } from '@/lib/blood/text'
import { addArea, closeForStudent, grantExtra, revealDonor, type CoordState } from '../actions'

type Props =
  | { mode: 'reveal'; requestId: string; donorId: string }
  | { mode: 'manage'; requestId: string; areas: { id: string; name: string }[] }

export function CoordinatorTools(props: Props) {
  return props.mode === 'reveal' ? <RevealDonor {...props} /> : <Manage {...props} />
}

function RevealDonor({ requestId, donorId }: { requestId: string; donorId: string }) {
  const [state, action, pending] = useActionState<CoordState, FormData>(revealDonor, {})
  const [confirm, setConfirm] = useState(false)
  if (state.phone) {
    return (
      <div className="flex flex-wrap items-center gap-3">
        <span>{state.first_name}</span>
        <a href={`tel:${state.phone}`} className="text-lg font-bold tabular underline underline-offset-4">{phoneLocal(state.phone)}</a>
      </div>
    )
  }
  return (
    <form action={action} className="flex flex-wrap items-center gap-2">
      <input type="hidden" name="request_id" value={requestId} />
      <input type="hidden" name="donor_id" value={donorId} />
      {confirm ? (
        <>
          <span className="text-sm text-muted">Viewing the number is logged under your name.</span>
          <Button type="submit" disabled={pending} className="min-h-10">Show number</Button>
        </>
      ) : (
        <Button type="button" tone="quiet" onClick={() => setConfirm(true)}>Show number to call yourself</Button>
      )}
      {state.error && <Notice tone="blood">{state.error}</Notice>}
    </form>
  )
}

function Manage({ requestId, areas }: { requestId: string; areas: { id: string; name: string }[] }) {
  const [grant, grantAction, granting] = useActionState<CoordState, FormData>(grantExtra, {})
  const [area, areaAction, adding] = useActionState<CoordState, FormData>(addArea, {})
  const [closed, closeAction, closing] = useActionState<CoordState, FormData>(closeForStudent, {})

  return (
    <section className="grid gap-5 rounded-xl border border-line bg-sheet p-4">
      <h2 className="text-lg font-bold">Coordinator actions</h2>

      <form action={grantAction} className="grid gap-3">
        <input type="hidden" name="request_id" value={requestId} />
        <Field label="Grant extra numbers" hint="Only after talking to the student and confirming. The reason is logged.">
          <select name="extra" defaultValue="1" className={inputClass}>
            <option value="1">1</option>
            <option value="2">2</option>
            <option value="3">3</option>
          </select>
        </Field>
        <input name="reason" required minLength={5} placeholder="Reason, e.g. confirmed the emergency by phone" className={inputClass} />
        <Button type="submit" disabled={granting}>Grant numbers</Button>
        {grant.error && <Notice tone="blood">{grant.error}</Notice>}
        {grant.ok && <Notice tone="go">{grant.ok}</Notice>}
      </form>

      <form action={areaAction} className="grid gap-3">
        <input type="hidden" name="request_id" value={requestId} />
        <Field label="Add another area">
          <select name="area_id" required defaultValue="" className={inputClass}>
            <option value="" disabled>Choose an area</option>
            {areas.map((a) => <option key={a.id} value={a.id}>{a.name}</option>)}
          </select>
        </Field>
        <Button type="submit" disabled={adding}>Add area</Button>
        {area.error && <Notice tone="blood">{area.error}</Notice>}
        {area.ok && <Notice tone="go">{area.ok}</Notice>}
      </form>

      <form action={closeAction} className="grid gap-3">
        <input type="hidden" name="request_id" value={requestId} />
        <input type="hidden" name="reason" value="arranged_elsewhere" />
        <Button type="submit" tone="quiet" disabled={closing}>Arranged elsewhere, close request</Button>
        {closed.error && <Notice tone="blood">{closed.error}</Notice>}
        {closed.ok && <Notice tone="go">{closed.ok}</Notice>}
      </form>
    </section>
  )
}
