import type { VolunteerMetrics } from '@/features/volunteer-dashboard/types'

export default function AttendanceOperationsMetrics({
  metrics,
  attendanceType,
}: {
  metrics: VolunteerMetrics
  attendanceType: 'meeting' | 'booth'
}){
  const totalLabel = attendanceType === 'booth' ? 'Assigned' : 'Total'
  const percentLabel = attendanceType === 'booth' ? 'Completion' : 'Attendance'
  const percentage = metrics.totalMembers > 0
    ? Math.round((attendanceType === 'booth'
      ? metrics.presentCount + metrics.absentCount
      : metrics.presentCount) / metrics.totalMembers * 100)
    : 0
  const cards = [
    [totalLabel, metrics.totalMembers, 'text-uiussc-charcoal'],
    ['Present', metrics.presentCount, 'text-emerald-700'],
    ['Absent', metrics.absentCount, 'text-red-700'],
    [`${percentLabel} %`, `${percentage}%`, 'text-uiussc-orange'],
  ] as const

  return (
    <section className="grid grid-cols-2 gap-3 lg:grid-cols-4" aria-label={`${attendanceType} attendance metrics`}>
      {cards.map(([label, value, color]) => (
        <div key={label} className="rounded-md border border-slate-200 bg-white p-4 shadow-sm">
          <p className="text-xs font-bold uppercase tracking-[0.12em] text-slate-500">{label}</p>
          <p className={`mt-2 text-2xl font-extrabold ${color}`}>{value}</p>
        </div>
      ))}
    </section>
  )
}
