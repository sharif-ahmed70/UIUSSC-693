'use client'

import { useState } from 'react'
import { Button, Field, GroupLabel, Notice, inputClass } from '@/components/ui'
import { num } from '@/lib/blood/text'
import { pause, reportMisuse, saveDetails, setConsent, withdraw, type DonorState, type DonorView } from './actions'

const questionBn: Record<string, string> = {
  wrong_number: 'Someone reported your number as wrong. Check it and save.',
  recent_donation_confirm: 'Someone said you donated recently. Please set your last donation date.',
  area_review: 'You couldn’t reach the area for a few requests. Please check your list of areas.',
  still_there_check: 'Several calls went unanswered. Please confirm your number is still right.',
  do_not_call: 'Someone reported that you no longer want calls. If that’s wrong, give consent again below. Otherwise, you don’t need to do anything.',
}

export function DonorPortal({ token, initial, areas }: { token: string; initial: DonorView; areas: { id: string; name: string }[] }) {
  const [view, setView] = useState<DonorView>(initial)
  const [msg, setMsg] = useState<DonorState>({})
  const [withdrawn, setWithdrawn] = useState(false)
  const [saving, setSaving] = useState(false)
  const [confirmWithdraw, setConfirmWithdraw] = useState(false)
  const [misuse, setMisuse] = useState('')
  const v = view

  // Every action returns the fresh donor view (or an error); one place applies it.
  const run = async (p: Promise<DonorState>) => {
    const next = await p
    if (next.view) setView(next.view)
    if (next.withdrawn) setWithdrawn(true)
    setMsg({ error: next.error, ok: next.ok })
  }

  if (withdrawn) {
    return (
      <section className="grid gap-4">
        <h1 className="text-3xl font-bold">Your number has been removed</h1>
        <p>No one will get your number from now on, and it won’t be added back from any future list. Thank you for standing with us.</p>
      </section>
    )
  }

  const paused = v.paused_until && new Date(v.paused_until) > new Date()

  return (
    <section className="grid gap-6">
      <div className="flex items-center gap-4">
        <GroupLabel group={v.blood_group} size="lg" />
        <div>
          <h1 className="text-3xl font-bold">{v.first_name}, your donor details</h1>
          <p className="text-muted">
            {v.status === 'active' && !paused ? 'You are on the call list.' : 'You are not on the call list right now.'}
          </p>
        </div>
      </div>

      <p className="rounded-xl bg-sheet p-4 text-[15px]">
        In the last 30 days, {num(v.shared_last_30_days)} verified students in need of blood received your number.
        Your number is shown for one specific request, to one person at a time.
      </p>

      {v.questions.map((q) => questionBn[q] && <Notice key={q}>{questionBn[q]}</Notice>)}
      {msg.error && <Notice tone="blood">{msg.error}</Notice>}
      {msg.ok && <Notice tone="go">{msg.ok}</Notice>}

      <form
        className="grid gap-4 rounded-xl bg-sheet p-4"
        onSubmit={async (e) => {
          e.preventDefault()
          setSaving(true)
          await run(saveDetails(token, {}, new FormData(e.currentTarget)))
          setSaving(false)
        }}
      >
        <h2 className="text-lg font-bold">Update your details</h2>
        <Field label="Name (only your first name is shown)">
          <input name="first_name" required defaultValue={v.first_name} className={inputClass} />
        </Field>
        <Field label="Phone number" hint={`Current: ${v.phone_masked ?? 'none'}. Typing the same number again confirms it.`}>
          <input name="phone" required inputMode="tel" placeholder="01XXXXXXXXX" className={`${inputClass} tabular`} />
        </Field>
        <fieldset className="grid gap-2">
          <legend className="mb-1 text-sm font-bold">Which areas can you travel to for donating?</legend>
          <div className="grid grid-cols-2 gap-2">
            {areas.map((a) => (
              <label key={a.id} className="flex items-center gap-2 rounded-lg border border-line px-3 py-2">
                <input type="checkbox" name="areas" value={a.id} defaultChecked={v.areas.includes(a.id)} className="h-5 w-5 accent-[var(--color-blood)]" />
                {a.name}
              </label>
            ))}
          </div>
        </fieldset>
        <Field label="When did you last donate?" hint="Leave blank if you don’t remember. No one will call you for 120 days after a donation.">
          <input name="last_donation_date" type="date" defaultValue={v.last_donation_date ?? ''} className={inputClass} />
        </Field>
        <Button tone="blood" type="submit" disabled={saving}>Save</Button>
      </form>

      <section className="grid gap-3 rounded-xl bg-sheet p-4">
        <h2 className="text-lg font-bold">Getting calls</h2>
        {v.consent_direct_share ? (
          <>
            <p className="text-[15px]">Verified UIU students who need blood can see your number directly.</p>
            <div className="flex flex-wrap gap-2">
              {paused ? (
                <Button onClick={() => run(pause(token, 0))}>End the pause</Button>
              ) : (
                <>
                  <Button onClick={() => run(pause(token, 7))}>Pause 1 week</Button>
                  <Button onClick={() => run(pause(token, 30))}>Pause 1 month</Button>
                  <Button onClick={() => run(pause(token, null))}>Pause until I turn it back on</Button>
                </>
              )}
            </div>
            <Button tone="quiet" className="justify-self-start" onClick={() => run(setConsent(token, false))}>Stop getting calls</Button>
          </>
        ) : (
          <>
            <p className="text-[15px]">You haven’t given consent yet, so no one will get your number.</p>
            <Button tone="go" onClick={() => run(setConsent(token, true))}>
              I consent: verified students may see my number
            </Button>
          </>
        )}
      </section>

      <section className="grid gap-3 rounded-xl bg-sheet p-4">
        <h2 className="text-lg font-bold">Got an unwanted call?</h2>
        <textarea
          value={misuse} onChange={(e) => setMisuse(e.target.value)} rows={3} maxLength={500}
          className="w-full rounded-lg border border-line p-2"
          placeholder="Briefly describe what happened. The blood team will look into it."
        />
        <Button disabled={!misuse.trim()} onClick={async () => { await run(reportMisuse(token, misuse)); setMisuse('') }}>
          Send report
        </Button>
      </section>

      <section className="grid gap-3">
        {confirmWithdraw ? (
          <div className="grid gap-2 rounded-xl border-2 border-blood bg-sheet p-4">
            <p>Your number, areas and details will be deleted permanently. This can’t be undone. Delete them?</p>
            <div className="flex gap-2">
              <Button tone="blood" onClick={() => run(withdraw(token))}>Yes, delete</Button>
              <Button onClick={() => setConfirmWithdraw(false)}>No</Button>
            </div>
          </div>
        ) : (
          <Button tone="quiet" className="justify-self-start text-blood" onClick={() => setConfirmWithdraw(true)}>
            Remove my name and number from the list
          </Button>
        )}
      </section>
    </section>
  )
}
