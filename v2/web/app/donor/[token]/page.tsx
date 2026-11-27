import { rpc, supabaseServer } from '@/lib/supabase/server'
import { errorText } from '@/lib/blood/text'
import { Notice } from '@/components/ui'
import type { DonorView } from './actions'
import { DonorPortal } from './DonorPortal'

export const dynamic = 'force-dynamic'

export default async function DonorPage({ params }: { params: Promise<{ token: string }> }) {
  const { token } = await params
  const res = await rpc<DonorView>('donor_portal', { p_token: token })
  if (!res.ok) {
    return (
      <section className="grid gap-4">
        <h1 className="text-2xl font-bold">ডোনারের তথ্য</h1>
        <Notice tone="blood">{errorText(res.code)}</Notice>
      </section>
    )
  }
  const supabase = await supabaseServer()
  const { data: areas } = await supabase.from('areas').select('id, name_bn').order('name_bn')
  return <DonorPortal token={token} initial={res.data} areas={(areas ?? []) as { id: string; name_bn: string }[]} />
}
