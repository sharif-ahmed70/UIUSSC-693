import Link from 'next/link'
import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'
import { num, componentText, formatDateTime, errorText, formatTime } from '@/lib/blood/text'
import { GroupLabel, Notice } from '@/components/ui'

export const dynamic = 'force-dynamic'

type Row = {
  id: string; ref: string; blood_group: string; component: string; units_needed: number; needed_at: string
  hospital: string; area_name: string; help_requested_at: string | null; help_note: string | null
  last_activity_at: string; stalled: boolean; opened_numbers: number; still_needed: number; requester_name: string
}
type Review = { id: string; kind: string; created_at: string; note: string | null }

const reviewBn: Record<string, string> = {
  wrong_number: 'Reported as a wrong number',
  do_not_call: 'Reported as not wanting calls',
  recent_donation_confirm: 'Donated recently, date to confirm',
  area_review: 'Repeated area mismatch',
  still_there_check: 'Missed several calls',
  abuse_report: 'Misuse reported by a donor',
}

export default async function CoordinatorHome() {
  const supabase = await supabaseServer()
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) redirect('/login?next=/coordinator')

  const [list, reviews] = await Promise.all([
    rpc<Row[]>('coord_open_requests'),
    rpc<Review[]>('coord_review_items'),
  ])
  if (!list.ok) return <Notice tone="blood">{errorText(list.code)}</Notice>

  return (
    <section className="grid gap-6">
      <div className="grid gap-1">
        <h1 className="text-3xl font-bold">Open requests</h1>
        <p className="text-muted">Requests that asked for help come first. No donor numbers are shown here.</p>
      </div>

      {list.data.length === 0 && <Notice tone="go">There are no open requests right now.</Notice>}

      <ul className="grid gap-3">
        {list.data.map((r) => (
          <li key={r.id}>
            <Link
              href={`/coordinator/${r.id}`}
              className={`flex gap-3 rounded-xl border bg-sheet p-4 hover:border-ink ${r.help_requested_at ? 'border-blood' : 'border-line'}`}
            >
              <GroupLabel group={r.blood_group} />
              <div className="grid min-w-0 gap-0.5 text-[15px]">
                <p className="font-bold">{num(r.units_needed)} {r.units_needed === 1 ? 'bag' : 'bags'} of {componentText[r.component].toLowerCase()}, {r.hospital}</p>
                <p className="text-muted">{r.area_name} · needed {formatDateTime(r.needed_at)}</p>
                <p>{r.requester_name} · {num(r.opened_numbers)} numbers opened, {num(r.still_needed)} more needed.</p>
                {r.help_requested_at && (
                  <p className="font-semibold text-blood">
                    Asked for help at {formatTime(r.help_requested_at)}{r.help_note ? `: ${r.help_note}` : ''}
                  </p>
                )}
                {r.stalled && <p className="text-wait">No update for over 2 hours</p>}
              </div>
            </Link>
          </li>
        ))}
      </ul>

      {reviews.ok && reviews.data.length > 0 && (
        <section className="grid gap-2">
          <h2 className="text-lg font-bold">Items to review ({num(reviews.data.length)})</h2>
          <ul className="grid gap-1 text-[15px]">
            {reviews.data.map((i) => (
              <li key={i.id} className="rounded-lg bg-sheet px-3 py-2">
                {reviewBn[i.kind] ?? i.kind}{i.note ? `: ${i.note}` : ''}
              </li>
            ))}
          </ul>
        </section>
      )}
    </section>
  )
}
