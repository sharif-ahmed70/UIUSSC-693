import AttendanceOperations from '@/components/volunteer-dashboard/AttendanceOperations'
import { getVolunteerDashboardData } from '@/features/volunteer-dashboard/queries'

type PageProps = { searchParams: Promise<{ eventId?: string; attendanceType?: string; search?: string; memberType?: string; department?: string; page?: string }> }

export default async function VolunteerAttendancePage({ searchParams }: PageProps){
  const params = await searchParams
  const attendanceType = params.attendanceType === 'booth' ? 'booth' : 'meeting'
  const data = await getVolunteerDashboardData({ eventId: params.eventId, attendanceType, search: params.search, memberType: params.memberType, department: params.department, page: Number(params.page) || 1 })
  return <AttendanceOperations data={data} attendanceType={attendanceType} />
}
