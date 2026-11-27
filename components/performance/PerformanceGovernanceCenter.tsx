import { finalizeKpiPeriodAction, transitionKpiPeriodAction } from '@/features/performance-kpi/governance-actions'
import type { AdvisorPerformanceSummary, PerformanceGovernanceDashboard } from '@/features/performance-kpi/governance-types'
import type { KpiPeriod } from '@/features/performance-kpi/types'

export default function PerformanceGovernanceCenter({
  governance,
  period,
  advisor,
  canManage,
}: {
  governance: PerformanceGovernanceDashboard
  period: KpiPeriod | null
  advisor: AdvisorPerformanceSummary | null
  canManage: boolean
}) {
  const actions = governance.actionCenter
  const cards = [
    ['Waiting for Review', actions.waitingForReview],
    ['Active Improvement Plans', actions.activeImprovementPlans],
    ['Pending Finalization', actions.pendingFinalization],
    ['Failed Improvement Plans', actions.failedImprovementPlans],
    ['Recognition Opportunities', actions.recognitionOpportunities],
  ]
  const transition = period ? nextTransition(period.status) : null

  return (
    <div className="space-y-5">
      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-start lg:justify-between">
          <div>
            <p className="text-xs font-bold uppercase text-uiussc-orange">Governance Cycle</p>
            <h2 className="mt-1 text-lg font-extrabold text-uiussc-charcoal">{period?.name ?? 'No evaluation period'}</h2>
            <p className="mt-1 text-sm text-slate-500">Status: <span className="font-bold capitalize text-uiussc-charcoal">{period?.status.replaceAll('_', ' ') ?? 'Unavailable'}</span></p>
          </div>
          {canManage && period && transition && (
            <form action={transition.finalize ? finalizeKpiPeriodAction : transitionKpiPeriodAction} className="grid w-full gap-2 sm:grid-cols-[1fr_auto] lg:max-w-xl">
              <input type="hidden" name="periodId" value={period.id} />
              {!transition.finalize && <input type="hidden" name="targetStatus" value={transition.status} />}
              <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">Decision reason
                <input name="reason" required minLength={3} className={controlClass} placeholder="Record the governance reason" />
              </label>
              <button type="submit" className={transition.finalize ? finalizeButton : primaryButton}>{transition.label}</button>
            </form>
          )}
        </div>
        <div className="mt-5 grid gap-2 sm:grid-cols-5" aria-label="KPI lifecycle">
          {['draft', 'active', 'under_review', 'finalized', 'archived'].map((status) => (
            <div key={status} className={period?.status === status ? activeStep : step}>{status.replaceAll('_', ' ')}</div>
          ))}
        </div>
      </section>

      <section>
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Action Required</h2>
        <div className="mt-3 grid gap-3 sm:grid-cols-2 xl:grid-cols-5">
          {cards.map(([label, value]) => <article key={label} className="rounded-md border border-slate-200 bg-white p-4"><p className="text-xs font-bold uppercase text-slate-500">{label}</p><p className="mt-2 text-2xl font-extrabold text-uiussc-charcoal">{value}</p></article>)}
        </div>
      </section>

      {advisor && (
        <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm">
          <h2 className="text-lg font-extrabold text-uiussc-charcoal">UIUSSC {advisor.year} Performance Summary</h2>
          <p className="mt-1 text-sm text-slate-500">Advisor-ready aggregate data. No member-level confidential scores are included.</p>
          <div className="mt-4 grid gap-3 sm:grid-cols-3 lg:grid-cols-6">
            <Metric label="Members" value={advisor.totalEvaluatedMembers} />
            <Metric label="Average KPI" value={`${advisor.averageKpi.toFixed(1)}%`} />
            <Metric label="Improvement Plans" value={advisor.improvementPlanCount} />
            <Metric label="Plans Completed" value={advisor.completedImprovementPlans} />
            <Metric label="Recognitions" value={advisor.recognitionCount} />
            <Metric label="Contributions" value={advisor.activityContributionCount} />
          </div>
          <div className="mt-4 flex flex-wrap gap-2 border-t border-slate-100 pt-4">
            <a href={`/admin/performance/reports/advisor?year=${advisor.year}&format=pdf`} className={reportButton}>Export Advisor PDF</a>
            <a href={`/admin/performance/reports/advisor?year=${advisor.year}&format=excel`} className={reportButton}>Export Advisor Excel</a>
          </div>
        </section>
      )}
    </div>
  )
}

function Metric({ label, value }: { label: string; value: string | number }) { return <div><p className="text-xs font-bold uppercase text-slate-400">{label}</p><p className="mt-1 font-extrabold text-uiussc-charcoal">{value}</p></div> }
function nextTransition(status: string) {
  if (status === 'draft') return { status: 'active', label: 'Activate Period', finalize: false }
  if (status === 'active') return { status: 'under_review', label: 'Begin Review', finalize: false }
  if (status === 'under_review') return { status: 'finalized', label: 'Finalize Evaluation', finalize: true }
  if (status === 'finalized') return { status: 'archived', label: 'Archive Period', finalize: false }
  return null
}
const controlClass = 'min-h-11 rounded-md border border-slate-200 px-3 py-2 font-normal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const primaryButton = 'min-h-11 self-end rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white'
const finalizeButton = 'min-h-11 self-end rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white'
const reportButton = 'min-h-10 rounded-md border border-uiussc-orange px-3 py-2 text-sm font-extrabold text-uiussc-orange'
const step = 'rounded-md bg-slate-100 px-3 py-2 text-center text-xs font-bold capitalize text-slate-500'
const activeStep = 'rounded-md bg-uiussc-charcoal px-3 py-2 text-center text-xs font-bold capitalize text-white'
