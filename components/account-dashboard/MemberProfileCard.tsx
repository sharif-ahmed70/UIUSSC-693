import { formatDisplayDate } from '@/lib/date'

export type MemberIdentity = {
  name: string
  email: string
  studentId: string | null
  department: string | null
  profilePhotoUrl: string | null
  joinedAt: string | null
}

export default function MemberProfileCard({ member }: { member: MemberIdentity }){
  const initial = member.name.trim().charAt(0).toUpperCase() || 'M'

  return (
    <section className="overflow-hidden rounded-lg bg-uiussc-charcoal text-white shadow-xl shadow-slate-900/10" aria-labelledby="member-welcome-heading">
      <div className="grid gap-6 p-6 sm:grid-cols-[auto_1fr] sm:items-center sm:p-8">
        {member.profilePhotoUrl ? (
          <img src={member.profilePhotoUrl} alt={`${member.name} profile`} className="size-24 rounded-full border-4 border-white/20 object-cover sm:size-28" />
        ) : (
          <div className="flex size-24 items-center justify-center rounded-full border-4 border-white/20 bg-uiussc-green text-3xl font-extrabold sm:size-28" aria-label="Profile picture not provided">
            {initial}
          </div>
        )}
        <div className="min-w-0">
          <p className="text-xs font-bold uppercase text-uiussc-orange">General Member</p>
          <h1 id="member-welcome-heading" className="mt-2 text-2xl font-extrabold leading-tight sm:text-3xl">Assalamu Alaikum, {member.name}</h1>
          <p className="mt-2 text-sm text-slate-300">UIU Social Services Club</p>
          <dl className="mt-5 grid gap-3 text-sm sm:grid-cols-2 lg:grid-cols-4">
            <ProfileDetail label="Student ID" value={member.studentId ?? 'Not recorded'} />
            <ProfileDetail label="Department" value={member.department ?? 'Not recorded'} />
            <ProfileDetail label="Membership" value="General Member" />
            <ProfileDetail label="Joined" value={member.joinedAt ? formatDisplayDate(member.joinedAt) : 'Not recorded'} />
          </dl>
        </div>
      </div>
    </section>
  )
}

function ProfileDetail({ label, value }: { label: string; value: string }){
  return (
    <div className="min-w-0 rounded-md bg-white/10 p-3">
      <dt className="text-xs font-bold uppercase text-slate-400">{label}</dt>
      <dd className="mt-1 break-words font-bold text-white">{value}</dd>
    </div>
  )
}
