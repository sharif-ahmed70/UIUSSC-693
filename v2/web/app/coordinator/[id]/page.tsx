import Link from 'next/link'
import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'
import { bn, componentBn, dateTimeBn, errorText, outcomeBn, phoneLocal, requestStatusBn, timeBn } from '@/lib/blood/text'
import type { Outcome, Snapshot } from '@/lib/blood/types'
import { GroupLabel, Notice } from '@/components/ui'
import { CoordinatorTools } from './CoordinatorTools'

export const dynamic = 'force-dynamic'

type Timeline = {
  request: Snapshot['request']
  progress: Snapshot['progress']
  help_note: string | null
  requester: { full_name: string; student_id: string; phone: string; method: string } | null
  contacts: {
    card_position: number; donor_id: string; opened_at: string; outcome: Outcome | null
    outcome_at: string | null; callback_at: string | null; history: { outcome: Outcome; at: string }[]
  }[]
  events: { action: string; at: string; detail: Record<string, unknown> }[]
}

const eventBn: Record<string, string> = {
  REQUEST_CREATED: 'রিকোয়েস্ট দেওয়া হয়েছে',
  CONTACT_REVEALED: 'একটি নম্বর খোলা হয়েছে',
  CONTACT_OUTCOME: 'ফলাফল জানানো হয়েছে',
  HELP_REQUESTED: 'সাহায্য চেয়েছেন',
  NEARBY_AREA_ADDED: 'কাছাকাছি এলাকা যোগ করেছেন',
  COORD_GRANTED_REVEALS: 'কো-অর্ডিনেটর অতিরিক্ত নম্বর দিয়েছেন',
  COORD_ADDED_AREA: 'কো-অর্ডিনেটর এলাকা যোগ করেছেন',
  COORD_CONTACT_REVEALED: 'কো-অর্ডিনেটর একজন ডোনারের নম্বর দেখেছেন',
  REQUEST_CLOSED: 'রিকোয়েস্ট বন্ধ হয়েছে',
}

export default async function CoordinatorRequest({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params
  const supabase = await supabaseServer()
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) redirect(`/login?next=/coordinator/${id}`)

  const [res, areas] = await Promise.all([
    rpc<Timeline>('coord_request_timeline', { p_request_id: id }),
    supabase.from('areas').select('id, name_bn').order('name_bn'),
  ])
  if (!res.ok) return <Notice tone="blood">{errorText(res.code)}</Notice>
  const t = res.data
  const r = t.request

  return (
    <section className="grid gap-6">
      <Link href="/coordinator" className="text-[15px] underline underline-offset-4">সব রিকোয়েস্ট</Link>

      <div className="flex gap-4 rounded-xl bg-sheet p-4">
        <GroupLabel group={r.blood_group} size="lg" />
        <div className="grid min-w-0 gap-0.5 text-[15px]">
          <h1 className="text-xl font-bold">{bn(r.units_needed)} ব্যাগ {componentBn[r.component]}</h1>
          <p>{r.hospital}। লাগবে {dateTimeBn(r.needed_at)}</p>
          <p className="text-muted">এলাকা: {r.areas.map((a) => a.name_bn).join(', ')}</p>
          <p className="font-semibold">এখনও {bn(t.progress.still_needed)} জন দরকার</p>
          <p className="text-sm text-muted tabular">{r.ref}। অবস্থা: {requestStatusBn[r.status] ?? r.status}</p>
        </div>
      </div>

      {t.requester && (
        <section className="grid gap-1 rounded-xl border border-line bg-sheet p-4 text-[15px]">
          <h2 className="font-bold">রিকোয়েস্টকারী</h2>
          <p>{t.requester.full_name}, আইডি <span className="tabular">{t.requester.student_id}</span></p>
          <a href={`tel:${t.requester.phone}`} className="text-lg font-bold tabular underline underline-offset-4">
            {phoneLocal(t.requester.phone)}
          </a>
          {t.help_note && <p className="mt-1 text-blood">সাহায্যের নোট: {t.help_note}</p>}
        </section>
      )}

      <section className="grid gap-2">
        <h2 className="text-lg font-bold">যাঁদের নম্বর খোলা হয়েছে</h2>
        {t.contacts.length === 0 && <p className="text-muted">এখনও কোনো নম্বর খোলা হয়নি।</p>}
        <ol className="grid gap-2">
          {t.contacts.map((c) => (
            <li key={c.donor_id} className="grid gap-1 rounded-lg bg-sheet p-3 text-[15px]">
              <p className="font-semibold">
                ডোনার {bn(c.card_position)}: {c.outcome ? outcomeBn[c.outcome] : 'ফলাফল এখনও জানানো হয়নি'}
              </p>
              <p className="text-muted">
                খোলা {timeBn(c.opened_at)}
                {c.history.map((h) => `; ${outcomeBn[h.outcome]} ${timeBn(h.at)}`).join('')}
              </p>
              {r.status === 'open' && <CoordinatorTools mode="reveal" requestId={r.id} donorId={c.donor_id} />}
            </li>
          ))}
        </ol>
      </section>

      {r.status === 'open' && (
        <CoordinatorTools mode="manage" requestId={r.id} areas={(areas.data ?? []) as { id: string; name_bn: string }[]} />
      )}

      <section className="grid gap-2">
        <h2 className="text-lg font-bold">সব ঘটনা</h2>
        <ol className="grid gap-1 text-[15px]">
          {t.events.map((e, i) => (
            <li key={i} className="flex gap-3">
              <span className="w-20 shrink-0 text-muted tabular">{timeBn(e.at)}</span>
              <span>
                {eventBn[e.action] ?? e.action}
                {typeof e.detail.outcome === 'string' && `: ${outcomeBn[e.detail.outcome as Outcome]}`}
                {e.detail.retry === true && ' (আবার কল)'}
              </span>
            </li>
          ))}
        </ol>
      </section>
    </section>
  )
}
