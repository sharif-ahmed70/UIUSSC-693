import AttendanceOperationsMetrics from './AttendanceOperationsMetrics'
import AttendanceOperationsTable from './AttendanceOperationsTable'
import AttendanceTypeToggle from './AttendanceTypeToggle'
import EventSelector from './EventSelector'
import type { VolunteerDashboardData } from '@/features/volunteer-dashboard/types'

export default function AttendanceOperations({ data, attendanceType }: { data: VolunteerDashboardData; attendanceType: 'meeting' | 'booth' }){
  return (
    <main className="min-w-0 space-y-5">
      <section className="rounded-md bg-uiussc-charcoal p-5 text-white shadow-xl shadow-slate-900/10 sm:p-6">
        <p className="text-xs font-bold uppercase tracking-[0.18em] text-uiussc-orange">Volunteer Department</p>
        <h1 className="mt-2 text-2xl font-extrabold sm:text-3xl">Attendance Operations</h1>
        <p className="mt-2 max-w-2xl text-sm leading-6 text-slate-300">Manage meeting attendance and assignment-backed booth duty attendance from the canonical roster.</p>
      </section>
      <AttendanceTypeToggle attendanceType={attendanceType} basePath="/staff/volunteer/attendance" />
      <EventSelector departmentId={data.department.id} events={data.events} selectedEvent={data.selectedEvent} module="attendance" attendanceType={attendanceType} canCreate={data.canCreateAttendanceEvent} basePath="/staff/volunteer/attendance" />
      {attendanceType === 'booth' && data.selectedEvent && (
        <section className="rounded-md border border-slate-200 bg-white p-4 shadow-sm">
          <p className="text-xs font-bold uppercase tracking-[0.12em] text-slate-500">Booth duty slot</p>
          <p className="mt-2 text-sm font-extrabold text-uiussc-charcoal">Assignment roster for {data.selectedEvent.title}</p>
          <p className="mt-1 text-xs text-slate-500">Each row shows the assigned duty, time slot, and location. Cancelled and unassigned volunteers are excluded.</p>
        </section>
      )}
      <AttendanceOperationsMetrics metrics={data.metrics} attendanceType={attendanceType} />
      <AttendanceOperationsTable attendanceEventId={data.selectedEvent?.attendanceEventId ?? null} attendanceType={attendanceType} members={data.members} canManage={data.canManageAttendance} canCorrect={data.canCorrectAttendance} totalCount={data.rosterTotal} page={data.rosterPage} pageSize={data.rosterPageSize} search={data.rosterSearch} memberType={data.rosterMemberType} department={data.rosterDepartment} available={data.rosterAvailable} />
    </main>
  )
}
