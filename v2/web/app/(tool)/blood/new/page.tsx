import { redirect } from 'next/navigation'
import { supabaseServer } from '@/lib/supabase/server'
import { RequestForm } from './RequestForm'
import { bloodServiceOpen } from '@/lib/blood/service'

export const dynamic = 'force-dynamic'

export default async function NewRequestPage() {
  const supabase = await supabaseServer()
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) redirect('/login?next=/blood/new')
  if (!(await bloodServiceOpen())) redirect('/blood')

  const { data } = await supabase
    .from('hospitals')
    .select('id, name, areas(name_bn)')
    .order('name')
  const hospitals = (data ?? []).map((h) => ({
    id: h.id as string,
    name: h.name as string,
    area_bn: (h.areas as unknown as { name_bn: string } | null)?.name_bn ?? '',
  }))

  return (
    <section className="grid gap-5">
      <h1 className="text-2xl font-bold">নতুন রিকোয়েস্ট</h1>
      <RequestForm hospitals={hospitals} />
    </section>
  )
}
