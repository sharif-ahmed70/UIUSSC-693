import Link from 'next/link'
import { calculateMemberKpiAction } from '@/features/performance-kpi/actions'
import type { KpiEvaluationSummary, KpiMember, KpiPeriod } from '@/features/performance-kpi/types'

export default function KpiMemberTable({ members, evaluations, period, canManage }: { members: KpiMember[]; evaluations: KpiEvaluationSummary[]; period: KpiPeriod | null; canManage: boolean }){
  const evaluationByProfile = new Map(evaluations.map((evaluation) => [evaluation.profileId, evaluation]))
  if(members.length === 0) return <div className="rounded-md border border-slate-200 bg-white p-8 text-center text-sm font-bold text-slate-500">No approved members match the current filters.</div>

  return (
    <div className="overflow-x-auto rounded-md border border-slate-200 bg-white shadow-sm">
      <table className="w-full min-w-[850px] text-left">
        <thead className="bg-slate-50 text-xs font-extrabold uppercase tracking-[0.1em] text-slate-500"><tr><th className="px-4 py-3">Member</th><th className="px-4 py-3">Department</th><th className="px-4 py-3">Position</th><th className="px-4 py-3">Current KPI</th><th className="px-4 py-3">Action</th></tr></thead>
        <tbody>{members.map((member) => {
          const evaluation = evaluationByProfile.get(member.profileId)
          return <tr key={member.profileId} className="border-t border-slate-100">
            <td className="px-4 py-3"><p className="font-extrabold text-uiussc-charcoal">{member.fullName}</p><p className="mt-1 text-xs text-slate-500">{member.studentId ?? 'Student ID not set'}</p></td>
            <td className="px-4 py-3 text-sm text-slate-600">{member.departmentName ?? 'No primary department'}</td>
            <td className="px-4 py-3 text-sm text-slate-600">{member.positionName ?? 'No active position'}</td>
            <td className="px-4 py-3">{evaluation ? <><p className="font-extrabold text-uiussc-charcoal">{evaluation.finalScore.toFixed(2)} / 100</p><p className="mt-1 text-xs font-bold text-slate-500">{evaluation.grade}</p></> : <span className="text-sm font-semibold text-slate-400">Not calculated</span>}</td>
            <td className="px-4 py-3"><div className="flex items-center gap-2">{evaluation && period && <Link href={`/admin/performance/member/${member.profileId}?periodId=${period.id}`} className="min-h-10 rounded-md bg-uiussc-charcoal px-3 py-2 text-sm font-extrabold text-white">Review</Link>}{canManage && period?.status === 'active' ? <form action={calculateMemberKpiAction}><input type="hidden" name="profileId" value={member.profileId} /><input type="hidden" name="periodId" value={period.id} /><button type="submit" className="min-h-10 rounded-md border border-uiussc-orange px-3 py-2 text-sm font-extrabold text-uiussc-orange transition hover:bg-orange-50 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/20">Calculate KPI</button></form> : <span className="text-xs font-bold text-slate-400">View only</span>}</div></td>
          </tr>
        })}</tbody>
      </table>
    </div>
  )
}
