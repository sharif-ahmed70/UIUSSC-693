import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import PositionReviewSummary from '@/components/event-checklists/PositionReviewSummary'
import { getPositionReviewFoundation } from '@/features/performance-review/queries'

type Props = {
  params: Promise<{ id: string }>
  searchParams: Promise<{ from?: string; to?: string; period?: string }>
}

export default async function VolunteerPerformancePage({ params, searchParams }: Props){
  const [{ id }, search] = await Promise.all([params, searchParams])
  const currentYear = new Date().getFullYear()
  const fromDate = search.from || `${currentYear}-01-01`
  const toDate = search.to || `${currentYear}-12-31`
  const review = await getPositionReviewFoundation(id, fromDate, toDate, search.period)
  if (!review) notFound()

  return (
    <div className="space-y-6">
      <Link href={`/admin/volunteers/${id}`} className="text-sm font-bold text-uiussc-orange">Back to volunteer</Link>
      <AdminHeader title={`${review.memberName} performance foundation`} description="Read-only attendance, checklist task, contribution, and position-review data." />
      <form className="grid gap-3 rounded-md border border-slate-200 bg-white p-4 sm:grid-cols-4">
        <label className="grid gap-2 text-sm font-bold">From<input name="from" type="date" defaultValue={fromDate} className="min-h-10 rounded-md border border-slate-200 px-3 font-normal" /></label>
        <label className="grid gap-2 text-sm font-bold">To<input name="to" type="date" defaultValue={toDate} className="min-h-10 rounded-md border border-slate-200 px-3 font-normal" /></label>
        <label className="grid gap-2 text-sm font-bold">Period label<input name="period" defaultValue={search.period ?? ''} placeholder="Summer 2026" className="min-h-10 rounded-md border border-slate-200 px-3 font-normal" /></label>
        <button type="submit" className="min-h-10 self-end rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white">Update period</button>
      </form>
      <PositionReviewSummary review={review} />
    </div>
  )
}
