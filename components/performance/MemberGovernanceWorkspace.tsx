import {
  awardPerformanceRecognitionAction,
  createGovernanceImprovementPlanAction,
  createGovernanceRecommendationAction,
  createReviewMeetingAction,
  requestKpiCorrectionAction,
} from '@/features/performance-kpi/governance-actions'
import { updateGovernanceImprovementPlanStatusAction } from '@/features/performance-kpi/governance-plan-actions'
import { reviewKpiCorrectionRequestAction } from '@/features/performance-kpi/governance-correction-actions'
import type { MemberKpiGovernance } from '@/features/performance-kpi/governance-types'
import { addKpiReviewNoteAction, upsertContributionReviewAction } from '@/features/performance-kpi/review-actions'
import type { MemberKpiReview, PerformanceReviewer } from '@/features/performance-kpi/review-types'

export default function MemberGovernanceWorkspace({ review, governance, reviewers, currentProfileId, canReview, canManage }: {
  review: MemberKpiReview
  governance: MemberKpiGovernance
  reviewers: PerformanceReviewer[]
  currentProfileId: string
  canReview: boolean
  canManage: boolean
}) {
  const periodMeetings = governance.meetings.filter((meeting) => meeting.periodId === review.period.id)
  return (
    <div className="space-y-5">
      {canReview && review.period.status === 'active' && (
        <section className={panelClass}>
          <h2 className={headingClass}>Contribution Review</h2>
          <p className={descriptionClass}>Contribution evidence can be recorded while KPI calculation is active.</p>
          <form action={upsertContributionReviewAction} className="mt-4 grid gap-3">
            <Hidden review={review} />
            <div className="grid gap-3 sm:grid-cols-4">
              {scoreFields.map(([name, label]) => <Field key={name} label={label}><select name={name} className={controlClass}>{[1,2,3,4,5].map((score) => <option key={score} value={score}>{score} / 5</option>)}</select></Field>)}
            </div>
            <Field label="Evidence and comments"><textarea name="reason" required minLength={3} rows={3} className={controlClass} /></Field>
            <button type="submit" className={primaryButton}>Save Contribution Review</button>
          </form>
        </section>
      )}

      {canReview && review.period.status === 'under_review' && (
        <div className="grid gap-5 xl:grid-cols-2">
          <section className={panelClass}>
            <h2 className={headingClass}>Performance Review Meeting</h2>
            <p className={descriptionClass}>Record the official discussion before creating a position recommendation.</p>
            <form action={createReviewMeetingAction} className="mt-4 grid gap-3">
              <Hidden review={review} />
              <Field label="Meeting date"><input name="meetingDate" type="date" required className={controlClass} /></Field>
              <Field label="Attendees"><select name="attendees" multiple required defaultValue={[currentProfileId]} className={`${controlClass} min-h-28`}>{reviewers.map((item) => <option key={item.profileId} value={item.profileId}>{item.fullName} - {item.positionName}</option>)}</select></Field>
              <Field label="Decision"><select name="decision" className={controlClass}>{decisions.map(([value,label]) => <option key={value} value={value}>{label}</option>)}</select></Field>
              <Field label="Discussion summary"><textarea name="discussionSummary" required minLength={3} rows={4} className={controlClass} /></Field>
              <button type="submit" className={primaryButton}>Record Review Meeting</button>
            </form>
          </section>

          <section className={panelClass}>
            <h2 className={headingClass}>Position Recommendation</h2>
            <p className={descriptionClass}>Recommendations retain the meeting reference and current KPI evidence snapshot.</p>
            <div className="mt-4 space-y-3">
              {periodMeetings.length === 0 ? <Empty text="Record a review meeting before creating a recommendation." /> : periodMeetings.map((meeting) => (
                <form key={meeting.id} action={createGovernanceRecommendationAction} className="rounded-md border border-slate-200 p-4">
                  <Hidden review={review} /><input type="hidden" name="meetingId" value={meeting.id} /><input type="hidden" name="recommendation" value={meeting.decision} />
                  <p className="text-sm font-extrabold text-uiussc-charcoal">{labelDecision(meeting.decision)}</p>
                  <p className="mt-1 text-xs text-slate-500">Meeting: {meeting.meetingDate}</p>
                  <textarea name="reason" required minLength={3} rows={3} className={`${controlClass} mt-3`} placeholder="Evidence-based recommendation reason" />
                  <button type="submit" className={`${secondaryButton} mt-3`}>Create Recommendation</button>
                </form>
              ))}
            </div>
          </section>

          <section className={panelClass}>
            <h2 className={headingClass}>Internal Review Note</h2>
            <form action={addKpiReviewNoteAction} className="mt-4 grid gap-3">
              <input type="hidden" name="profileId" value={review.member.profileId} /><input type="hidden" name="evaluationId" value={review.evaluation.id} />
              <Field label="Note"><textarea name="comment" required minLength={3} rows={3} className={controlClass} /></Field>
              <button type="submit" className={primaryButton}>Add Review Note</button>
            </form>
          </section>

          <section className={panelClass}>
            <h2 className={headingClass}>Improvement Plan</h2>
            {review.performanceReviews.length === 0 ? <div className="mt-4"><Empty text="Create a meeting-backed recommendation first." /></div> : (
              <form action={createGovernanceImprovementPlanAction} className="mt-4 grid gap-3">
                <input type="hidden" name="profileId" value={review.member.profileId} />
                <Field label="Recommendation"><select name="reviewId" className={controlClass}>{review.performanceReviews.map((item) => <option key={item.id} value={item.id}>{item.periodName}: {labelDecision(item.recommendation)}</option>)}</select></Field>
                <Field label="Development opportunity"><textarea name="issue" required minLength={3} rows={2} className={controlClass} /></Field>
                <Field label="Expected action"><textarea name="actionPlan" required minLength={3} rows={2} className={controlClass} /></Field>
                <Field label="Success criteria"><textarea name="successCriteria" required minLength={3} rows={2} className={controlClass} /></Field>
                <div className="grid gap-3 sm:grid-cols-2"><Field label="Start date"><input name="startDate" type="date" required className={controlClass} /></Field><Field label="End date"><input name="endDate" type="date" required className={controlClass} /></Field></div>
                <div className="grid gap-3 sm:grid-cols-2"><Field label="Target KPI"><input name="targetScore" type="number" min="0" max="100" step="0.01" required className={controlClass} /></Field><Field label="Review date"><input name="reviewDate" type="date" required className={controlClass} /></Field></div>
                <Field label="Assigned reviewer"><select name="assignedReviewerId" className={controlClass}>{reviewers.map((item) => <option key={item.profileId} value={item.profileId}>{item.fullName} - {item.positionName}</option>)}</select></Field>
                <button type="submit" className={primaryButton}>Create Improvement Plan</button>
              </form>
            )}
          </section>
        </div>
      )}

      {canReview && ['under_review', 'finalized'].includes(review.period.status) && (
        <section className={panelClass}>
          <h2 className={headingClass}>Performance Recognition</h2>
          <p className={descriptionClass}>Record positive contributions without creating a public ranking.</p>
          <form action={awardPerformanceRecognitionAction} className="mt-4 grid gap-3 sm:grid-cols-2">
            <Hidden review={review} />
            <Field label="Recognition type"><select name="recognitionType" className={controlClass}><option value="outstanding_event_contribution">Outstanding Event Contribution</option><option value="leadership_support">Leadership Support</option><option value="volunteer_excellence">Volunteer Excellence</option></select></Field>
            <Field label="Title"><input name="title" required minLength={3} className={controlClass} /></Field>
            <div className="sm:col-span-2"><Field label="Description"><textarea name="description" required minLength={3} rows={3} className={controlClass} /></Field></div>
            <button type="submit" className={primaryButton}>Award Recognition</button>
          </form>
        </section>
      )}

      {canReview && review.period.status === 'finalized' && (
        <section className={panelClass}>
          <h2 className={headingClass}>Correction Request</h2>
          <p className={descriptionClass}>Finalized scores remain frozen. Any proposed correction requires a separately audited request.</p>
          <form action={requestKpiCorrectionAction} className="mt-4 grid gap-3">
            <input type="hidden" name="profileId" value={review.member.profileId} /><input type="hidden" name="evaluationId" value={review.evaluation.id} />
            <Field label="Reason"><textarea name="reason" required minLength={3} rows={2} className={controlClass} /></Field>
            <Field label="Requested changes"><textarea name="requestedChanges" required minLength={3} rows={3} className={controlClass} /></Field>
            <button type="submit" className={secondaryButton}>Submit Correction Request</button>
          </form>
        </section>
      )}

      <GovernanceHistory review={review} governance={governance} canReview={canReview} canManage={canManage} />
    </div>
  )
}

function GovernanceHistory({ review, governance, canReview, canManage }: { review: MemberKpiReview; governance: MemberKpiGovernance; canReview: boolean; canManage: boolean }) {
  return <div className="grid gap-5 xl:grid-cols-2">
    <section className={panelClass}><h2 className={headingClass}>Review Meeting Records</h2><div className="mt-4 space-y-3">{governance.meetings.length === 0 ? <Empty text="No review meetings recorded." /> : governance.meetings.map((item) => <article key={item.id} className={recordClass}><strong>{item.periodName}: {labelDecision(item.decision)}</strong><p className="mt-2 text-sm text-slate-600">{item.discussionSummary}</p><p className="mt-2 text-xs text-slate-500">{item.meetingDate} | Recorded by {item.createdByName}</p></article>)}</div></section>
    <section className={panelClass}><h2 className={headingClass}>Recognition History</h2><div className="mt-4 space-y-3">{governance.recognitions.length === 0 ? <Empty text="No recognition recorded." /> : governance.recognitions.map((item) => <article key={item.id} className={recordClass}><strong>{item.title}</strong><p className="mt-2 text-sm text-slate-600">{item.description}</p><p className="mt-2 text-xs text-slate-500">{item.periodName ?? 'General recognition'} | {item.givenByName}</p></article>)}</div></section>
    <section className={panelClass}><h2 className={headingClass}>Improvement Plan Status</h2><div className="mt-4 space-y-3">{review.improvementPlans.length === 0 ? <Empty text="No improvement plans recorded." /> : review.improvementPlans.map((plan) => <article key={plan.id} className={recordClass}><strong>{plan.issue}</strong><p className="mt-2 text-sm text-slate-600">{plan.actionPlan}</p><p className="mt-2 text-xs text-slate-500">Review: {plan.reviewDate} | {plan.assignedReviewerName}</p>{canReview && <form action={updateGovernanceImprovementPlanStatusAction} className="mt-3 flex gap-2"><input type="hidden" name="profileId" value={review.member.profileId} /><input type="hidden" name="planId" value={plan.id} /><select name="status" defaultValue={plan.status} className={controlClass}><option value="active">Active</option><option value="completed">Completed</option><option value="failed">Failed</option><option value="closed">Closed</option></select><button type="submit" className={secondaryButton}>Update</button></form>}</article>)}</div></section>
    <section className={panelClass}><h2 className={headingClass}>Correction and Re-evaluation History</h2><div className="mt-4 space-y-3">{governance.correctionRequests.map((item) => <article key={item.id} className={recordClass}><strong>{item.periodName}: {item.status}</strong><p className="mt-2 text-sm text-slate-600">{item.reason}</p>{canManage && item.status === 'pending' && <form action={reviewKpiCorrectionRequestAction} className="mt-3 grid gap-2"><input type="hidden" name="profileId" value={review.member.profileId} /><input type="hidden" name="requestId" value={item.id} /><select name="status" className={controlClass}><option value="approved">Approve</option><option value="rejected">Reject</option><option value="closed">Close</option></select><input name="reason" required minLength={3} className={controlClass} placeholder="Decision reason" /><button type="submit" className={secondaryButton}>Record Decision</button></form>}</article>)}{governance.reEvaluations.map((item) => <article key={item.id} className={recordClass}><strong>{item.previousPeriod} to {item.currentPeriod}: {item.result}</strong><p className="mt-2 text-sm text-slate-600">{item.previousScore.toFixed(1)}% to {item.currentScore.toFixed(1)}%</p></article>)}{governance.correctionRequests.length === 0 && governance.reEvaluations.length === 0 && <Empty text="No correction or re-evaluation history recorded." />}</div></section>
  </div>
}

function Hidden({ review }: { review: MemberKpiReview }) { return <><input type="hidden" name="profileId" value={review.member.profileId} /><input type="hidden" name="periodId" value={review.period.id} /></> }
function Field({ label, children }: { label: string; children: React.ReactNode }) { return <label className="grid gap-1 text-sm font-bold text-uiussc-charcoal">{label}{children}</label> }
function Empty({ text }: { text: string }) { return <p className="text-sm text-slate-500">{text}</p> }
function labelDecision(value: string) { return decisions.find(([key]) => key === value)?.[1] ?? value.replaceAll('_', ' ') }
const decisions = [['continue_position','Continue Position'],['improvement_required','Improvement Required'],['position_change_recommended','Position Change Recommended'],['role_end_recommended','Role End Recommended']] as const
const scoreFields = [['leadershipScore','Leadership'],['teamworkScore','Teamwork'],['initiativeScore','Initiative'],['problemSolvingScore','Problem Solving']] as const
const panelClass = 'rounded-md border border-slate-200 bg-white p-5 shadow-sm'
const recordClass = 'rounded-md border border-slate-200 p-4 text-uiussc-charcoal'
const headingClass = 'text-lg font-extrabold text-uiussc-charcoal'
const descriptionClass = 'mt-1 text-sm text-slate-500'
const controlClass = 'min-h-11 w-full rounded-md border border-slate-200 bg-white px-3 py-2 font-normal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20'
const primaryButton = 'min-h-11 rounded-md bg-uiussc-charcoal px-4 py-2 text-sm font-extrabold text-white'
const secondaryButton = 'min-h-10 rounded-md border border-uiussc-orange px-3 py-2 text-sm font-extrabold text-uiussc-orange'
