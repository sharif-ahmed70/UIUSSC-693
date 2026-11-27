import type { ImpactCategorySummary, ImpactDepartmentContribution, ImpactSdgSummary, ImpactVolunteerContribution } from '@/features/impact/analytics-types'

export function ImpactSdgPanel({ rows }: { rows: ImpactSdgSummary[] }){
  return <Panel title="SDG Contribution" description="Verified activity alignment with the Sustainable Development Goals.">{rows.length === 0 ? <Empty /> : <div className="grid gap-3 sm:grid-cols-2">{rows.map((row) => <article key={row.sdgId} className="rounded-md border border-slate-200 p-4"><p className="text-xs font-extrabold uppercase text-emerald-700">SDG {row.goalNumber}</p><h3 className="mt-1 font-extrabold text-uiussc-charcoal">{row.name}</h3><p className="mt-3 text-sm text-slate-600">{row.eventCount} events · {row.beneficiaryCount.toLocaleString()} beneficiaries</p></article>)}</div>}</Panel>
}

export function ImpactDepartmentPanel({ rows }: { rows: ImpactDepartmentContribution[] }){
  return <Panel title="Department Contribution" description="Calculated from event assignments, attendance, and completed tasks.">{rows.length === 0 ? <Empty /> : <div className="overflow-x-auto"><table className="w-full min-w-[560px] text-left text-sm"><thead className="border-b border-slate-200 text-xs uppercase text-slate-500"><tr><th className="py-3">Department</th><th className="py-3">Events</th><th className="py-3">Hours</th><th className="py-3">Tasks</th></tr></thead><tbody className="divide-y divide-slate-100">{rows.map((row) => <tr key={row.departmentId}><td className="py-3 font-extrabold text-uiussc-charcoal">{row.departmentName}</td><td className="py-3">{row.eventsSupported}</td><td className="py-3">{row.volunteerHours}</td><td className="py-3">{row.completedTasks}</td></tr>)}</tbody></table></div>}</Panel>
}

export function ImpactCategoryPanel({ rows }: { rows: ImpactCategorySummary[] }){
  const max = Math.max(1, ...rows.map((row) => row.beneficiaryCount))
  return <Panel title="Major Impact Categories" description="Activity and beneficiary distribution by impact category.">{rows.length === 0 ? <Empty /> : <div className="space-y-4">{rows.map((row) => <div key={row.categoryId}><div className="flex justify-between gap-3 text-sm"><span className="font-extrabold text-uiussc-charcoal">{row.categoryName}</span><span className="text-slate-500">{row.eventCount} events · {row.beneficiaryCount.toLocaleString()} reached</span></div><div className="mt-2 h-2 overflow-hidden rounded bg-slate-100"><div className="h-full rounded bg-uiussc-orange" style={{ width: `${Math.max(3, Math.round(row.beneficiaryCount / max * 100))}%` }} /></div></div>)}</div>}</Panel>
}

export function ImpactVolunteerPanel({ contribution }: { contribution: ImpactVolunteerContribution }){
  return <Panel title="Volunteer Contribution" description="Distinct operational volunteers and server-calculated hours."><dl className="grid gap-4 sm:grid-cols-3"><Stat label="Active volunteers" value={contribution.activeVolunteers} /><Stat label="Calculated hours" value={contribution.calculatedVolunteerHours} /><Stat label="Average hours/member" value={contribution.averageHoursPerVolunteer} /></dl></Panel>
}

function Panel({ title, description, children }: { title: string; description: string; children: React.ReactNode }){ return <section className="rounded-md border border-slate-200 bg-white p-5 shadow-sm"><h2 className="text-xl font-extrabold text-uiussc-charcoal">{title}</h2><p className="mt-1 text-sm text-slate-600">{description}</p><div className="mt-5">{children}</div></section> }
function Empty(){ return <p className="rounded-md bg-slate-50 p-4 text-sm text-slate-600">No contribution data is available for this selection.</p> }
function Stat({ label, value }: { label: string; value: number }){ return <div><dt className="text-xs font-bold uppercase text-slate-500">{label}</dt><dd className="mt-1 text-2xl font-extrabold text-uiussc-charcoal">{value.toLocaleString()}</dd></div> }

