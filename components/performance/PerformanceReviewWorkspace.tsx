import {
  addKpiReviewNoteAction,
  createImprovementPlanAction,
  createPerformanceReviewAction,
  updateImprovementPlanStatusAction,
  updatePerformanceReviewAction,
  upsertContributionReviewAction,
} from '@/features/performance-kpi/review-actions'
import type { MemberKpiReview, PerformanceReviewer } from '@/features/performance-kpi/review-types'

export default function PerformanceReviewWorkspace({
  review,
  reviewers,
  canReview,
}: {
  review: MemberKpiReview
  reviewers: PerformanceReviewer[]
  canReview: boolean
}) {
  return (
    <div className="grid gap-5 xl:grid-cols-2">
      <section className={panelClass}>
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Position Review</h2>
        <p className="mt-1 text-sm text-slate-500">Record a fair, evidence-based recommendation. This does not automatically change a position.</p>
        {canReview && (
          <form action={createPerformanceReviewAction} className="mt-4 grid gap-3">
            <Hidden review={review} />
            <Field label="Recommendation">
              <select name="recommendation" required className={controlClass}>
                {recommendations.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
              </select>
            </Field>
            <Field label="Reason"><textarea name="reason" required minLength={3} rows={3} className={controlClass} /></Field>
            <button type="submit" className={primaryButton}>Create Performance Review</button>
          </form>
        )}
        <div className="mt-5 space-y-3">
          {review.performanceReviews.length === 0 ? <Empty text="No position review has been recorded." /> : review.performanceReviews.map((item) => (
            <article key={item.id} className="rounded-md border border-slate-200 p-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <strong className="text-sm text-uiussc-charcoal">{labelRecommendation(item.recommendation)}</strong>
                <span className="text-xs text-slate-500">{item.reviewerName}</span>
              </div>
              <p className="mt-2 text-sm text-slate-600">{item.reason}</p>
              {canReview && (
                <details className="mt-3">
                  <summary className="cursor-pointer text-xs font-bold text-uiussc-orange">Update recommendation</summary>
                  <form action={updatePerformanceReviewAction} className="mt-3 grid gap-3">
                    <input type="hidden" name="profileId" value={review.member.profileId} />
                    <input type="hidden" name="reviewId" value={item.id} />
                    <select name="recommendation" defaultValue={item.recommendation} className={controlClass}>
                      {recommendations.map(([value, label]) => <option key={value} value={value}>{label}</option>)}
                    </select>
                    <textarea name="reason" defaultValue={item.reason} required minLength={3} rows={2} className={controlClass} />
                    <button type="submit" className={secondaryButton}>Update Review</button>
                  </form>
                </details>
              )}
            </article>
          ))}
        </div>
      </section>

      <section className={panelClass}>
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Improvement Plans</h2>
        <p className="mt-1 text-sm text-slate-500">Use development-focused actions with a named reviewer and follow-up date.</p>
        {canReview && review.performanceReviews.length > 0 && reviewers.length > 0 && (
          <form action={createImprovementPlanAction} className="mt-4 grid gap-3">
            <input type="hidden" name="profileId" value={review.member.profileId} />
            <Field label="Related review"><select name="reviewId" className={controlClass}>{review.performanceReviews.map((item) => <option key={item.id} value={item.id}>{item.periodName}: {labelRecommendation(item.recommendation)}</option>)}</select></Field>
            <Field label="Development opportunity"><textarea name="issue" required minLength={3} rows={2} className={controlClass} /></Field>
            <Field label="Expected improvement"><textarea name="actionPlan" required minLength={3} rows={3} className={controlClass} /></Field>
            <div className="grid gap-3 sm:grid-cols-2">
              <Field label="Assigned reviewer"><select name="assignedReviewerId" className={controlClass}>{reviewers.map((item) => <option key={item.profileId} value={item.profileId}>{item.fullName} - {item.positionName}</option>)}</select></Field>
              <Field label="Review date"><input name="reviewDate" type="date" required className={controlClass} /></Field>
            </div>
            <button type="submit" className={primaryButton}>Create Improvement Plan</button>
          </form>
        )}
        <div className="mt-5 space-y-3">
          {review.improvementPlans.length === 0 ? <Empty text="No improvement plan is active or recorded." /> : review.improvementPlans.map((plan) => (
            <article key={plan.id} className="rounded-md border border-slate-200 p-4">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <strong className="text-sm text-uiussc-charcoal">{plan.issue}</strong>
                <span className={plan.status === 'active' ? activeBadge : neutralBadge}>{plan.status}</span>
              </div>
              <p className="mt-2 text-sm text-slate-600">{plan.actionPlan}</p>
              <p className="mt-2 text-xs font-semibold text-slate-500">Reviewer: {plan.assignedReviewerName} | Review date: {plan.reviewDate}</p>
              {canReview && (
                <form action={updateImprovementPlanStatusAction} className="mt-3 flex flex-wrap gap-2">
                  <input type="hidden" name="profileId" value={review.member.profileId} />
                  <input type="hidden" name="planId" value={plan.id} />
                  <select name="status" defaultValue={plan.status} className={controlClass}><option value="active">Active</option><option value="completed">Completed</option><option value="closed">Closed</option></select>
                  <button type="submit" className={secondaryButton}>Update Status</button>
                </form>
              )}
            </article>
          ))}
        </div>
      </section>

      <section className={panelClass}>
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Contribution Review</h2>
        {canReview && (
          <form action={upsertContributionReviewAction} className="mt-4 grid gap-3">
            <Hidden review={review} />
            <div className="grid gap-3 sm:grid-cols-2">
              {['leadershipScore', 'teamworkScore', 'initiativeScore', 'problemSolvingScore'].map((name) => (
                <Field key={name} label={scoreLabel(name)}><select name={name} className={controlClass}>{[1, 2, 3, 4, 5].map((score) => <option key={score} value={score}>{score} / 5</option>)}</select></Field>
              ))}
            </div>
            <Field label="Evidence and comments"><textarea name="reason" required minLength={3} rows={3} className={controlClass} /></Field>
            <button type="submit" className={primaryButton}>Save Contribution Review</button>
          </form>
        )}
      </section>

      <section className={panelClass}>
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Internal Review Notes</h2>
        {canReview && (
          <form action={addKpiReviewNoteAction} className="mt-4 grid gap-3">
            <input type="hidden" name="profileId" value={review.member.profileId} />
            <input type="hidden" name="evaluationId" value={review.evaluation.id} />
            <Field label="Review note"><textarea name="comment" required minLength={3} rows={3} className={controlClass} /></Field>
            <button type="submit" className={primaryButton}>Add Review Note</button>
          </form>
        )}
        <div className="mt-5 space-y-3">
          {review.reviewNotes.length === 0 ? <Empty text="No internal review notes have been added." /> : review.reviewNotes.map((note) => (
            <article key={note.id} className="rounded-md bg-slate-50 p-3">
              <p className="text-sm text-slate-700">{note.comment}</p>
              <p className="mt-2 text-xs font-semibold text-slate-500">{note.reviewerName}</p>
            </article>
          ))}
        </div>
      </section>
    </div>
  )
}

function Hidden({ review }: { review: MemberKpiReview }) {
  return <><input type="hidden" name="profileId" value={review.member.profileId} /><input type="hidden" name="periodId" value={review.period.id} /></>
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">{label}{children}</label>
}

function Empty({ text }: { text: string }) { return <p className="text-sm text-slate-500">{text}</p> }

function labelRecommendation(value: string) { return recommendations.find(([key]) => key === value)?.[1] ?? value }
function scoreLabel(value: string) { return value.replace('Score', '').replace(/([A-Z])/g, ' $1').trim() }

const recommendations = [
  ['continue_position', 'Continue Position'], ['improvement_required', 'Improvement Required'],
  ['position_change_recommended', 'Position Change Recommended'], ['role_end_recommended', 'Role End Recommended'],
] as const
const panelClass = 'rounded-md border border-slate-200 bg-white p-5 shadow-sm'
const controlClass = 'min-h-11 w-full rounded-md border border-slate-200 bg-white px-3 py-2 font-normal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const primaryButton = 'min-h-11 rounded-md bg-uiussc-orange px-4 py-2 text-sm font-extrabold text-white focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const secondaryButton = 'min-h-10 rounded-md border border-uiussc-orange px-3 py-2 text-sm font-extrabold text-uiussc-orange focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const activeBadge = 'rounded-full bg-amber-100 px-2.5 py-1 text-xs font-bold capitalize text-amber-800'
const neutralBadge = 'rounded-full bg-slate-100 px-2.5 py-1 text-xs font-bold capitalize text-slate-600'
