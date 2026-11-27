import Link from 'next/link'
import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'
import { bn, componentBn, dateTimeBn, errorText, timeBn } from '@/lib/blood/text'
import { GroupLabel, Notice } from '@/components/ui'

export const dynamic = 'force-dynamic'

type Row = {
  id: string; ref: string; blood_group: string; component: string; units_needed: number; needed_at: string
  hospital: string; area_bn: string; help_requested_at: string | null; help_note: string | null
  last_activity_at: string; stalled: boolean; opened_numbers: number; still_needed: number; requester_name: string
}
type Review = { id: string; kind: string; created_at: string; note: string | null }

const reviewBn: Record<string, string> = {
  wrong_number: 'ভুল নম্বরের রিপোর্ট',
  do_not_call: 'আর কল চান না, এমন রিপোর্ট',
  recent_donation_confirm: 'সম্প্রতি রক্তদান, তারিখ নিশ্চিত করা বাকি',
  area_review: 'এলাকা নিয়ে বারবার আপত্তি',
  still_there_check: 'কয়েকবার ফোন ধরেননি',
  abuse_report: 'ডোনারের অপব্যবহার রিপোর্ট',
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
        <h1 className="text-2xl font-bold">খোলা রিকোয়েস্ট</h1>
        <p className="text-muted">সাহায্য চাওয়া রিকোয়েস্টগুলো শুরুতে আছে। কোনো ডোনারের নম্বর এখানে দেখানো হয় না।</p>
      </div>

      {list.data.length === 0 && <Notice tone="go">এখন কোনো খোলা রিকোয়েস্ট নেই।</Notice>}

      <ul className="grid gap-3">
        {list.data.map((r) => (
          <li key={r.id}>
            <Link
              href={`/coordinator/${r.id}`}
              className={`flex gap-3 rounded-xl border bg-sheet p-4 hover:border-ink ${r.help_requested_at ? 'border-blood' : 'border-line'}`}
            >
              <GroupLabel group={r.blood_group} />
              <div className="grid min-w-0 gap-0.5 text-[15px]">
                <p className="font-bold">{bn(r.units_needed)} ব্যাগ {componentBn[r.component]}, {r.hospital}</p>
                <p className="text-muted">{r.area_bn}। লাগবে {dateTimeBn(r.needed_at)}</p>
                <p>{r.requester_name}। {bn(r.opened_numbers)}টি নম্বর খোলা হয়েছে, এখনও {bn(r.still_needed)} জন দরকার।</p>
                {r.help_requested_at && (
                  <p className="font-semibold text-blood">
                    {timeBn(r.help_requested_at)}-এ সাহায্য চেয়েছেন{r.help_note ? `: ${r.help_note}` : ''}
                  </p>
                )}
                {r.stalled && <p className="text-wait">২ ঘণ্টার বেশি কোনো আপডেট নেই</p>}
              </div>
            </Link>
          </li>
        ))}
      </ul>

      {reviews.ok && reviews.data.length > 0 && (
        <section className="grid gap-2">
          <h2 className="text-lg font-bold">যাচাই করার মতো বিষয় ({bn(reviews.data.length)})</h2>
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
