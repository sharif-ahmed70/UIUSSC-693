'use client'

import Link from 'next/link'
import { useCallback, useEffect, useState, type ReactNode } from 'react'
import { Button, GroupLabel, Notice } from '@/components/ui'
import type { Card, Outcome, Snapshot } from '@/lib/blood/types'
import {
  blockText, num, componentText, formatDateTime, errorText, finalOutcomes, outcomeText, outcomeOrder,
  phoneLocal, revealStatusText, formatTime,
} from '@/lib/blood/text'
import { addNearbyArea, askForHelp, closeRequest, refreshRequest, reportOutcome, revealContact } from '../actions'

type Contact = { first_name: string; phone: string; openedAt: number }

export function RequestView({ initial, teamHours }: { initial: Snapshot; teamHours: ReactNode }) {
  const [snap, setSnap] = useState(initial)
  // Numbers live only in memory for this visit. Nothing is cached or stored in the browser.
  const [contacts, setContacts] = useState<Record<string, Contact>>({})
  const [message, setMessage] = useState<{ tone: 'wait' | 'blood' | 'go'; text: string } | null>(null)
  const [pending, setPending] = useState<string | null>(null)
  const r = snap.request
  const open = r.status === 'open'

  const refresh = useCallback(async () => {
    const res = await refreshRequest(r.id)
    if (res.ok) setSnap(res.data)
  }, [r.id])

  // Busy donors free up over time; refresh quietly while the page is visible.
  useEffect(() => {
    if (!open) return
    const t = setInterval(() => { if (document.visibilityState === 'visible') refresh() }, 30_000)
    return () => clearInterval(t)
  }, [open, refresh])

  async function reveal(card: Card) {
    setPending(card.card_id)
    setMessage(null)
    const res = await revealContact(r.id, card.card_id)
    setPending(null)
    if (!res.ok) return setMessage({ tone: 'blood', text: errorText(res.code) })
    const data = res.data
    if (data.status === 'ok' && 'phone' in data) {
      setContacts((c) => ({ ...c, [card.card_id]: { first_name: data.first_name, phone: data.phone, openedAt: Date.now() } }))
    } else {
      const retryAt = 'retry_at' in data ? data.retry_at : undefined
      const extra = retryAt ? ` Try after ${formatTime(retryAt)}.` : ''
      setMessage({ tone: 'wait', text: (revealStatusText[data.status] ?? 'This can’t be opened right now.') + extra })
    }
    await refresh()
  }

  async function report(card: Card, outcome: Outcome, minutes?: number) {
    if (!card.opened) return
    setPending(card.card_id)
    setMessage(null)
    const res = await reportOutcome(card.opened.reveal_id, outcome, minutes)
    setPending(null)
    if (!res.ok) return setMessage({ tone: 'blood', text: errorText(res.code) })
    setSnap(res.data)
    // Calling again must go back through the server so the donor is held and timers apply.
    if (outcome !== 'agreed') {
      setContacts((c) => {
        const { [card.card_id]: _gone, ...rest } = c
        return rest
      })
    }
    if (outcome === 'agreed') setMessage({ tone: 'go', text: 'Good news. Give the donor the hospital address and time.' })
  }

  return (
    <div className="grid gap-5">
      <RequestHeader snap={snap} />

      {!open ? (
        <Closed snap={snap} />
      ) : (
        <>
          {message && <Notice tone={message.tone}>{message.text}</Notice>}
          {snap.next_reveal.reason && !['outcome_pending', 'not_needed'].includes(snap.next_reveal.reason)
            && !(snap.next_reveal.reason === 'no_available_donor' && snap.cards.length === 0) && (
            <Notice tone="wait">
              {blockText[snap.next_reveal.reason] ?? ''}
            </Notice>
          )}

          <ol className="grid gap-3" aria-label="Donor cards">
            {snap.cards.map((card) => (
              <DonorCard
                key={card.card_id} card={card} contact={contacts[card.card_id]}
                blockReason={snap.next_reveal.reason} pending={pending === card.card_id}
                onReveal={() => reveal(card)} onReport={(o, m) => report(card, o, m)}
              />
            ))}
            {snap.cards.length === 0 && (
              <li className="rounded-xl border border-dashed border-line bg-sheet p-5 text-muted">
                No suitable donor is available right now. Add a nearby area or ask for help.
              </li>
            )}
          </ol>

          <p className="text-sm text-muted tabular">
            You can open {num(Math.max(0, snap.quota.daily_limit - snap.quota.daily_used))} more new numbers in 24 hours.
            Calling the same donor again does not count.
          </p>

          <NearbyAreas snap={snap} onAdd={async (id) => {
            const res = await addNearbyArea(r.id, id)
            if (res.ok) setSnap(res.data); else setMessage({ tone: 'blood', text: errorText(res.code) })
          }} />

          {teamHours}

          <CloseRequest onClose={async (reason) => {
            const res = await closeRequest(r.id, reason)
            if (res.ok) setSnap(res.data); else setMessage({ tone: 'blood', text: errorText(res.code) })
          }} />

          <HelpBar snap={snap} onHelp={async (note) => {
            const res = await askForHelp(r.id, note)
            if (res.ok) {
              setSnap(res.data)
              setMessage({ tone: 'go', text: 'The blood team has been told. They will look at your updates and get in touch.' })
            } else setMessage({ tone: 'blood', text: errorText(res.code) })
          }} />
        </>
      )}
    </div>
  )
}

function RequestHeader({ snap }: { snap: Snapshot }) {
  const r = snap.request
  const p = snap.progress
  return (
    <section className="flex gap-4 rounded-xl bg-sheet p-4">
      <GroupLabel group={r.blood_group} size="lg" />
      <div className="grid min-w-0 gap-0.5">
        <h1 className="text-xl font-bold">{num(r.units_needed)} {r.units_needed === 1 ? 'bag' : 'bags'} of {componentText[r.component].toLowerCase()}</h1>
        <p className="text-[15px]">{r.hospital}, {r.areas.find((a) => a.added_by === 'hospital')?.name}</p>
        <p className="text-[15px] text-muted">Needed {formatDateTime(r.needed_at)}</p>
        {(r.units_needed > 1 || p.agreed + p.donated > 0) && (
          <p className="mt-1 font-semibold">
            {p.donated > 0 && `${num(p.donated)} donated, `}
            {p.agreed > 0 && `${num(p.agreed)} agreed. `}
            {p.still_needed > 0 ? `${num(p.still_needed)} more needed.` : 'No one else is needed.'}
          </p>
        )}
        <p className="text-sm text-muted tabular">Reference {r.ref}</p>
      </div>
    </section>
  )
}

function hints(card: Card) {
  const areas = card.matching_areas.join(', ')
  const donation = {
    unknown: 'Last donation date not given',
    over_4_months: 'Last donated over 4 months ago (self-reported)',
    within_4_months: 'Last donated within 4 months (self-reported)',
  }[card.last_donation_hint]
  const shared = {
    never: 'Number not shared with anyone before',
    over_30_days: 'No one got this number in the last 30 days',
    within_30_days: 'One person got this number in the last 30 days',
    opened_by_you: '',
  }[card.shared_hint]
  return { areas, donation, shared }
}

function DonorCard({
  card, contact, blockReason, pending, onReveal, onReport,
}: {
  card: Card
  contact?: Contact
  blockReason: string | null
  pending: boolean
  onReveal: () => void
  onReport: (o: Outcome, minutes?: number) => void
}) {
  const h = hints(card)
  const o = card.opened
  const isFinal = o?.outcome ? finalOutcomes.includes(o.outcome) : false
  const dim = card.state === 'busy' || card.state === 'locked' || isFinal

  return (
    <li className={`grid gap-3 rounded-xl border bg-sheet p-4 ${contact ? 'border-ink' : 'border-line'} ${dim ? 'opacity-70' : ''}`}>
      <div className="flex gap-3">
        <GroupLabel group={card.blood_group} />
        <div className="grid min-w-0 gap-0.5 text-[15px]">
          <h2 className="text-lg font-bold">Donor {num(card.position)}</h2>
          <p>Can travel to: {h.areas}</p>
          <p className="text-muted">{h.donation}</p>
          {h.shared && <p className="text-muted">{h.shared}</p>}
        </div>
      </div>

      {card.state === 'available' && (
        <Button tone="blood" onClick={onReveal} disabled={pending}>{pending ? 'Opening…' : 'Show number'}</Button>
      )}
      {card.state === 'locked' && (
        <p className="text-[15px] text-muted">
          {blockReason === 'outcome_pending' ? 'Tell us how the last call went and this one opens.' : blockText[blockReason ?? ''] ?? ''}
        </p>
      )}
      {card.state === 'busy' && <p className="text-[15px] text-wait">Talking to someone else right now. Check again shortly.</p>}

      {o && (
        <OpenedContact card={card} contact={contact} pending={pending} onReveal={onReveal} onReport={onReport} isFinal={isFinal} />
      )}
    </li>
  )
}

function OpenedContact({
  card, contact, pending, isFinal, onReveal, onReport,
}: {
  card: Card
  contact?: Contact
  pending: boolean
  isFinal: boolean
  onReveal: () => void
  onReport: (o: Outcome, minutes?: number) => void
}) {
  const o = card.opened!
  const [now, setNow] = useState(() => Date.now())
  const [askMinutes, setAskMinutes] = useState(false)

  // Drives the one-minute "no answer" countdown and the retry button appearing on time.
  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), contact ? 5_000 : 15_000)
    return () => clearInterval(t)
  }, [contact])

  const waitSeconds = contact ? Math.max(0, 60 - Math.floor((now - contact.openedAt) / 1000)) : 0
  const retryLater = o.outcome === 'no_answer' && o.retry_at && new Date(o.retry_at).getTime() > now

  return (
    <div className="grid gap-3 reveal-in">
      {o.outcome && (
        <p className={`text-[15px] font-semibold ${o.outcome === 'agreed' || o.outcome === 'donated' ? 'text-go' : 'text-wait'}`}>
          {outcomeText[o.outcome]}
          {o.outcome === 'call_back' && o.callback_at && `, call at ${formatTime(o.callback_at)}`}
          {o.outcome === 'no_answer' && o.retry_at && `, you can call again at ${formatTime(o.retry_at)}`}
        </p>
      )}

      {!isFinal && contact && (
        <div className="grid gap-2 rounded-lg bg-ground p-3">
          <p className="text-[15px]">{contact.first_name}</p>
          <p className="text-3xl font-bold tracking-wide tabular" translate="no">{phoneLocal(contact.phone)}</p>
          <a href={`tel:${contact.phone}`} className="grid min-h-12 place-items-center rounded-lg bg-go font-semibold text-white">
            Call
          </a>
          {o.hold_expires_at && (
            <p className="text-sm text-muted">This donor is held for you until {formatTime(o.hold_expires_at)}.</p>
          )}
        </div>
      )}

      {!isFinal && !contact && !retryLater && (
        <Button onClick={onReveal} disabled={pending}>Show number again (doesn’t count)</Button>
      )}

      {!isFinal && contact && (
        <div className="grid gap-2">
          <p className="text-[15px] font-semibold">How did the call go?</p>
          {askMinutes ? (
            <div className="flex flex-wrap gap-2">
              {[30, 60, 180].map((m) => (
                <Button key={m} onClick={() => { setAskMinutes(false); onReport('call_back', m) }} disabled={pending}>
                  {m === 30 ? 'In 30 minutes' : m === 60 ? 'In 1 hour' : 'In 3 hours'}
                </Button>
              ))}
              <Button tone="quiet" onClick={() => setAskMinutes(false)}>Cancel</Button>
            </div>
          ) : (
            <div className="grid grid-cols-2 gap-2">
              {outcomeOrder.filter((x) => !(o.outcome === 'agreed' && x === 'agreed')).map((x) => (
                <Button
                  key={x}
                  tone={x === 'agreed' ? 'go' : 'plain'}
                  className={`min-h-11 text-[15px] ${x === 'wrong_number' || x === 'do_not_call' ? 'text-blood' : ''}`}
                  disabled={pending || (x === 'no_answer' && waitSeconds > 0)}
                  onClick={() => (x === 'call_back' ? setAskMinutes(true) : onReport(x))}
                >
                  {x === 'no_answer' && waitSeconds > 0 ? `No answer (${num(waitSeconds)}s)` : outcomeText[x]}
                </Button>
              ))}
              {o.outcome === 'agreed' && (
                <Button tone="go" className="col-span-2" disabled={pending} onClick={() => onReport('donated')}>
                  Donation done
                </Button>
              )}
            </div>
          )}
        </div>
      )}

      {!isFinal && !contact && o.outcome === 'agreed' && (
        <Button tone="go" disabled={pending} onClick={() => onReport('donated')}>Donation done</Button>
      )}
    </div>
  )
}

function NearbyAreas({ snap, onAdd }: { snap: Snapshot; onAdd: (id: string) => Promise<void> }) {
  const [busy, setBusy] = useState(false)
  if (snap.nearby_areas.length === 0) return null
  return (
    <section className="grid gap-2">
      <h2 className="font-semibold">Also look for donors in nearby areas</h2>
      <div className="flex flex-wrap gap-2">
        {snap.nearby_areas.map((a) => (
          <button
            key={a.id} type="button" disabled={busy}
            className="rounded-full border border-line bg-sheet px-3 py-1.5 text-[15px] hover:border-ink"
            onClick={async () => { setBusy(true); await onAdd(a.id); setBusy(false) }}
          >
            + {a.name}
          </button>
        ))}
      </div>
    </section>
  )
}

function HelpBar({ snap, onHelp }: { snap: Snapshot; onHelp: (note: string) => Promise<void> }) {
  const [open, setOpen] = useState(false)
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)
  const asked = snap.request.help_requested_at
  return (
    <div className="fixed inset-x-0 bottom-0 z-10 border-t border-line bg-sheet/95 pb-[env(safe-area-inset-bottom)] backdrop-blur">
      <div className="mx-auto grid max-w-xl gap-2 px-4 py-3">
        {open ? (
          <>
            <label htmlFor="help_note" className="font-semibold">Anything to tell the blood team? (optional)</label>
            <textarea
              id="help_note" value={note} onChange={(e) => setNote(e.target.value)} maxLength={500} rows={2}
              className="w-full rounded-lg border border-line p-2"
              placeholder="For example: none of the three answer, needed by 8 pm"
            />
            <div className="flex gap-2">
              <Button tone="blood" className="flex-1" disabled={busy}
                onClick={async () => { setBusy(true); await onHelp(note); setBusy(false); setOpen(false) }}>
                Tell the blood team
              </Button>
              <Button onClick={() => setOpen(false)}>Cancel</Button>
            </div>
          </>
        ) : (
          <div className="flex items-center gap-3">
            <Button tone="blood" className="flex-1" onClick={() => setOpen(true)}>Get help</Button>
            {asked && <span className="text-sm text-muted">Team told at {formatTime(asked)}</span>}
          </div>
        )}
      </div>
    </div>
  )
}

function CloseRequest({ onClose }: { onClose: (r: 'arranged_elsewhere' | 'no_longer_needed') => Promise<void> }) {
  const [confirm, setConfirm] = useState<null | 'arranged_elsewhere' | 'no_longer_needed'>(null)
  if (confirm) {
    return (
      <div className="grid gap-2 rounded-xl border border-line bg-sheet p-4">
        <p>Closing the request frees the donors held for you. Close it?</p>
        <div className="flex gap-2">
          <Button tone="blood" onClick={() => onClose(confirm)}>Yes, close it</Button>
          <Button onClick={() => setConfirm(null)}>No</Button>
        </div>
      </div>
    )
  }
  return (
    <div className="flex flex-wrap gap-x-5 gap-y-2">
      <Button tone="quiet" onClick={() => setConfirm('arranged_elsewhere')}>Arranged elsewhere</Button>
      <Button tone="quiet" onClick={() => setConfirm('no_longer_needed')}>No longer needed</Button>
    </div>
  )
}

function Closed({ snap }: { snap: Snapshot }) {
  const text = {
    fulfilled: 'The donation is done. Thank you, and thanks to the donor.',
    closed_elsewhere: 'The request was closed because blood was arranged elsewhere.',
    cancelled: 'The request has been closed.',
    expired: 'The request expired because the time it was needed has passed.',
    open: '',
  }[snap.request.status]
  return (
    <div className="grid gap-4">
      <Notice tone="go">{text}</Notice>
      <Link href="/blood" className="font-semibold underline underline-offset-4">Back to the blood service</Link>
    </div>
  )
}
