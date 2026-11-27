import type { MemberKpiReview } from '@/features/performance-kpi/review-types'

export default function PerformanceScoreBreakdown({ review }: { review: MemberKpiReview }) {
  const { evaluation } = review
  const metrics = [
    {
      title: 'Attendance', score: evaluation.attendanceScore, maximum: 40,
      details: [
        `${evaluation.attendedSessions} of ${evaluation.totalRequiredSessions} required sessions attended`,
        `${evaluation.attendancePercentage.toFixed(1)}% attendance`,
      ],
    },
    {
      title: 'Task Performance', score: evaluation.taskScore, maximum: 40,
      details: [
        `${evaluation.completedTasks} of ${evaluation.assignedTasks} tasks completed`,
        `${evaluation.delayedTasks} delayed, ${evaluation.revisionRequests} revisions`,
        `${evaluation.approvedSubmissions} approved submissions`,
      ],
    },
    {
      title: 'Contribution', score: evaluation.contributionScore, maximum: 20,
      details: review.contributionReviews.length > 0
        ? review.contributionReviews.map((item) => `${item.reviewerName}: ${item.reason}`)
        : ['No contribution review has been recorded.'],
    },
  ]

  return (
    <div className="space-y-4">
      <section className="grid gap-4 md:grid-cols-[220px_1fr]">
        <article className="rounded-md bg-uiussc-charcoal p-5 text-white">
          <p className="text-xs font-bold uppercase text-slate-300">Overall KPI</p>
          <p className="mt-2 text-4xl font-extrabold">{evaluation.finalScore.toFixed(1)}%</p>
          <p className="mt-3 text-sm font-bold text-uiussc-orange">{evaluation.grade}</p>
        </article>
        <div className="grid gap-3 sm:grid-cols-3">
          {metrics.map((metric) => (
            <article key={metric.title} className="rounded-md border border-slate-200 bg-white p-4">
              <div className="flex items-baseline justify-between gap-3">
                <h2 className="font-extrabold text-uiussc-charcoal">{metric.title}</h2>
                <strong className="text-uiussc-orange">{metric.score.toFixed(1)}/{metric.maximum}</strong>
              </div>
              <div className="mt-3 h-2 overflow-hidden rounded-full bg-slate-100">
                <div className="h-full rounded-full bg-uiussc-green" style={{ width: `${Math.min(100, metric.score / metric.maximum * 100)}%` }} />
              </div>
              <ul className="mt-3 space-y-1 text-xs text-slate-600">
                {metric.details.map((detail) => <li key={detail}>{detail}</li>)}
              </ul>
            </article>
          ))}
        </div>
      </section>
    </div>
  )
}
