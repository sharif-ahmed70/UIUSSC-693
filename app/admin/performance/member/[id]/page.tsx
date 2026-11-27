import Link from 'next/link'
import { notFound } from 'next/navigation'
import AdminHeader from '@/components/admin/AdminHeader'
import MemberGovernanceWorkspace from '@/components/performance/MemberGovernanceWorkspace'
import PerformanceHistory from '@/components/performance/PerformanceHistory'
import PerformanceReviewWorkspace from '@/components/performance/PerformanceReviewWorkspace'
import PerformanceScoreBreakdown from '@/components/performance/PerformanceScoreBreakdown'
import { getAdminContext } from '@/features/admin/queries/getAdminContext'
import { getPerformanceKpiData } from '@/features/performance-kpi/queries'
import { getMemberKpiGovernance } from '@/features/performance-kpi/governance-queries'
import { getMemberKpiReview, getPerformanceReviewers } from '@/features/performance-kpi/review-queries'
import { formatDisplayDate, formatEventDate } from '@/lib/date'

type Props = {
  params: Promise<{ id: string }>
  searchParams: Promise<{ periodId?: string }>
}

export default async function MemberPerformancePage({ params, searchParams }: Props) {
  const [{ id }, search] = await Promise.all([params, searchParams])
  const [review, governance, reviewers, context, foundation] = await Promise.all([
    getMemberKpiReview(id, search.periodId),
    getMemberKpiGovernance(id),
    getPerformanceReviewers(),
    getAdminContext(),
    getPerformanceKpiData({ periodId: search.periodId }),
  ])
  if (!review || !governance || !context.permissions.canViewPerformance || !foundation || !context.staff.profile) notFound()

  const reportBase = `/admin/performance/reports/member/${id}?periodId=${review.period.id}`
  return (
    <div className="space-y-6">
      <Link href={`/admin/performance?periodId=${review.period.id}`} className="text-sm font-bold text-uiussc-orange">Back to Performance Dashboard</Link>
      <AdminHeader title={`${review.member.fullName} Performance Review`} description="Confidential Core Panel evaluation, development planning, and audit record." />

      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
          <div className="grid gap-2 text-sm text-slate-600 sm:grid-cols-2 lg:grid-cols-4">
            <Detail label="Position" value={review.member.positionName} />
            <Detail label="Department" value={review.member.departmentName} />
            <Detail label="Student ID" value={review.member.studentId ?? 'Not set'} />
            <Detail label="Join Date" value={review.member.joinDate ? formatDisplayDate(review.member.joinDate) : 'Not set'} />
            <Detail label="Position Since" value={review.member.positionStart ? formatEventDate(review.member.positionStart) : 'Not set'} />
            <Detail label="Evaluation Period" value={review.period.name} />
          </div>
          <div className="flex flex-wrap gap-2">
            <a href={`${reportBase}&format=pdf`} className={secondaryButton}>Export PDF</a>
            <a href={`${reportBase}&format=excel`} className={secondaryButton}>Export Excel</a>
          </div>
        </div>
        {foundation.periods.length > 1 && (
          <form method="get" className="mt-4 flex flex-wrap items-end gap-2 border-t border-slate-100 pt-4">
            <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Review period
              <select name="periodId" defaultValue={review.period.id} className={controlClass}>
                {foundation.periods.map((period) => <option key={period.id} value={period.id}>{period.name}</option>)}
              </select>
            </label>
            <button type="submit" className={primaryButton}>View Period</button>
          </form>
        )}
      </section>

      <PerformanceScoreBreakdown review={review} />
      <PerformanceHistory review={review} />
      <MemberGovernanceWorkspace review={review} governance={governance} reviewers={reviewers} currentProfileId={context.staff.profile.id} canReview={context.permissions.canReviewPerformance} canManage={context.permissions.canManagePerformance} />
      <PerformanceReviewWorkspace review={review} reviewers={reviewers} canReview={false} />
    </div>
  )
}

function Detail({ label, value }: { label: string; value: string }) {
  return <div><p className="text-xs font-bold uppercase text-slate-400">{label}</p><p className="mt-1 font-bold text-uiussc-charcoal">{value}</p></div>
}

const controlClass = 'min-h-10 rounded-md border border-slate-200 bg-white px-3 py-2 font-normal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const primaryButton = 'min-h-10 rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const secondaryButton = 'min-h-10 rounded-md border border-uiussc-orange px-3 py-2 text-sm font-extrabold text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
