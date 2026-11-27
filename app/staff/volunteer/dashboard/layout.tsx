'use client'

import { useEffect, type ReactNode } from 'react'
import { useRouter, useSearchParams } from 'next/navigation'

export default function VolunteerDashboardCompatibilityLayout({ children }: { children: ReactNode }){
  const router = useRouter()
  const searchParams = useSearchParams()
  const module = searchParams.get('module')
  const redirectsToAttendance = !module || module === 'attendance'

  useEffect(() => {
    if(!redirectsToAttendance) return
    const nextParams = new URLSearchParams(searchParams.toString())
    nextParams.delete('module')
    router.replace(`/staff/volunteer/attendance?${nextParams.toString()}`)
  }, [redirectsToAttendance, router, searchParams])

  if(redirectsToAttendance){
    return <div className="rounded-md border border-slate-200 bg-white p-6 text-sm font-bold text-slate-600" role="status">Opening attendance operations...</div>
  }

  return children
}
