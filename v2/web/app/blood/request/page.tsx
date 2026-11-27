import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'
import type { Snapshot } from '@/lib/blood/types'
import { TeamHours } from '@/components/TeamHours'
import { RequestView } from './RequestView'

export const dynamic = 'force-dynamic'

export default async function RequestPage() {
  const supabase = await supabaseServer()
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) redirect('/login?next=/blood/request')

  const res = await rpc<Snapshot | null>('get_my_request', { p_request_id: null })
  if (!res.ok || !res.data) redirect('/blood')

  return <RequestView initial={res.data} teamHours={<TeamHours />} />
}
