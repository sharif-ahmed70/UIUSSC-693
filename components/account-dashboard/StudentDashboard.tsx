import Link from 'next/link'
import CommunityContent from './CommunityContent'
import type { CommunityDashboardData } from '@/features/account-dashboard/types'

type StudentIdentity = {
  name: string
  email: string
  studentId: string
  department: string
}

export default function StudentDashboard({ student, data }: { student: StudentIdentity; data: CommunityDashboardData }){
  return (
    <main className="bg-uiussc-ivory py-8 sm:py-10">
      <div className="mx-auto max-w-6xl space-y-8 px-4 sm:px-6">
        <section className="rounded-lg bg-uiussc-navy p-6 text-white shadow-xl shadow-slate-900/10 sm:p-8">
          <div className="flex flex-wrap items-start justify-between gap-5">
            <div>
              <p className="text-xs font-bold uppercase text-emerald-300">UIU Student Community</p>
              <h1 className="mt-2 text-3xl font-extrabold">Student Dashboard</h1>
              <p className="mt-3 max-w-2xl text-sm leading-6 text-slate-200">Follow UIUSSC activities, announcements, and humanitarian initiatives across campus.</p>
            </div>
            <div className="rounded-md border border-white/20 bg-white/10 px-4 py-3 text-sm">
              <p className="font-bold">Verified UIU account</p>
              <p className="mt-1 break-all text-slate-200">{student.email}</p>
            </div>
          </div>
        </section>

        <section className="rounded-lg border border-slate-200 bg-white p-5 shadow-sm" aria-labelledby="student-profile-heading">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <p className="text-xs font-bold uppercase text-uiussc-green">Account profile</p>
              <h2 id="student-profile-heading" className="mt-1 text-xl font-extrabold text-uiussc-navy">{student.name}</h2>
            </div>
            <span className="rounded-full bg-emerald-50 px-3 py-1 text-xs font-bold text-emerald-800">UIU Student</span>
          </div>
          <dl className="mt-5 grid gap-4 sm:grid-cols-3">
            <ProfileItem label="Student ID" value={student.studentId} />
            <ProfileItem label="Department" value={student.department} />
            <ProfileItem label="Account Type" value="UIU Student (Non Club Member)" />
          </dl>
        </section>

        <section className="grid gap-4 sm:grid-cols-3" aria-label="Student actions">
          <Action href="/blood/request" title="Request blood support" description="Submit a request for review by the UIUSSC Blood Department." primary />
          <Action href="/events" title="Explore events" description="Find upcoming social service and awareness activities." />
          <Action href="/register" title="Club membership" description="Review your current account classification and registration status." />
        </section>

        {!data.contentAvailable && <p className="rounded-md border border-amber-200 bg-amber-50 p-4 text-sm font-semibold text-amber-900">Some community updates are temporarily unavailable.</p>}
        <CommunityContent data={data} />
      </div>
    </main>
  )
}

function ProfileItem({ label, value }: { label: string; value: string }){
  return (
    <div className="rounded-md bg-slate-50 p-4">
      <dt className="text-xs font-bold uppercase text-slate-500">{label}</dt>
      <dd className="mt-1 text-sm font-bold text-uiussc-navy">{value}</dd>
    </div>
  )
}

function Action({ href, title, description, primary = false }: { href: string; title: string; description: string; primary?: boolean }){
  return (
    <Link href={href} className={`rounded-lg border p-5 shadow-sm transition hover:-translate-y-0.5 hover:shadow-lg focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-green/20 ${primary ? 'border-uiussc-green bg-emerald-50' : 'border-slate-200 bg-white'}`}>
      <h2 className="font-extrabold text-uiussc-navy">{title}</h2>
      <p className="mt-2 text-sm leading-6 text-slate-600">{description}</p>
    </Link>
  )
}
