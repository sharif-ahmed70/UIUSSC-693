'use client'

import { useActionState, useState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { phoneLocal } from '@/lib/blood/text'
import { addArea, closeForStudent, grantExtra, revealDonor, type CoordState } from '../actions'

type Props =
  | { mode: 'reveal'; requestId: string; donorId: string }
  | { mode: 'manage'; requestId: string; areas: { id: string; name_bn: string }[] }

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
          <span className="text-sm text-muted">নম্বর দেখার ঘটনা আপনার নামে লগ হবে।</span>
          <Button type="submit" disabled={pending} className="min-h-10">নম্বর দেখান</Button>
        </>
      ) : (
        <Button type="button" tone="quiet" onClick={() => setConfirm(true)}>নিজে কল করতে নম্বর দেখুন</Button>
      )}
      {state.error && <Notice tone="blood">{state.error}</Notice>}
    </form>
  )
}

function Manage({ requestId, areas }: { requestId: string; areas: { id: string; name_bn: string }[] }) {
  const [grant, grantAction, granting] = useActionState<CoordState, FormData>(grantExtra, {})
  const [area, areaAction, adding] = useActionState<CoordState, FormData>(addArea, {})
  const [closed, closeAction, closing] = useActionState<CoordState, FormData>(closeForStudent, {})

  return (
    <section className="grid gap-5 rounded-xl border border-line bg-sheet p-4">
      <h2 className="text-lg font-bold">কো-অর্ডিনেটরের কাজ</h2>

      <form action={grantAction} className="grid gap-3">
        <input type="hidden" name="request_id" value={requestId} />
        <Field label="অতিরিক্ত নম্বর দিন" hint="শিক্ষার্থীর সঙ্গে কথা বলে নিশ্চিত হলে তবেই। কারণ লগে থাকবে।">
          <select name="extra" defaultValue="1" className={inputClass}>
            <option value="1">১টি</option>
            <option value="2">২টি</option>
            <option value="3">৩টি</option>
          </select>
        </Field>
        <input name="reason" required minLength={5} placeholder="কারণ, যেমন: ফোনে কথা বলে জরুরি অবস্থা নিশ্চিত" className={inputClass} />
        <Button type="submit" disabled={granting}>নম্বর দিন</Button>
        {grant.error && <Notice tone="blood">{grant.error}</Notice>}
        {grant.ok && <Notice tone="go">{grant.ok}</Notice>}
      </form>

      <form action={areaAction} className="grid gap-3">
        <input type="hidden" name="request_id" value={requestId} />
        <Field label="আরেকটি এলাকা যোগ করুন">
          <select name="area_id" required defaultValue="" className={inputClass}>
            <option value="" disabled>বেছে নিন</option>
            {areas.map((a) => <option key={a.id} value={a.id}>{a.name_bn}</option>)}
          </select>
        </Field>
        <Button type="submit" disabled={adding}>এলাকা যোগ করুন</Button>
        {area.error && <Notice tone="blood">{area.error}</Notice>}
        {area.ok && <Notice tone="go">{area.ok}</Notice>}
      </form>

      <form action={closeAction} className="grid gap-3">
        <input type="hidden" name="request_id" value={requestId} />
        <input type="hidden" name="reason" value="arranged_elsewhere" />
        <Button type="submit" tone="quiet" disabled={closing}>অন্য জায়গা থেকে ব্যবস্থা হয়েছে, বন্ধ করুন</Button>
        {closed.error && <Notice tone="blood">{closed.error}</Notice>}
        {closed.ok && <Notice tone="go">{closed.ok}</Notice>}
      </form>
    </section>
  )
}
