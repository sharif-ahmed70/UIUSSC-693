import Link from 'next/link'
import { notFound } from 'next/navigation'
import BloodActionForm from '@/components/blood/BloodActionForm'
import { createBloodMatchAction, requestNextBloodDonorBatchAction } from '@/features/blood/actions'
import { formatBloodAvailability, formatBloodMatchStatus } from '@/features/blood/labels'
import { getBloodCapabilities, getBloodRequestDetail, getSuggestedBloodDonors } from '@/features/blood/queries'

type BloodMatchPageProps = {
  params: Promise<{ id: string }>
}

export default async function BloodMatchPage({ params }: BloodMatchPageProps){
  const { id } = await params
  const [detail, capabilities, donors] = await Promise.all([getBloodRequestDetail(id), getBloodCapabilities(), getSuggestedBloodDonors(id)])

  if (!detail || !capabilities.canManageMatches) {
    notFound()
  }

  return (
    <div className="space-y-6">
      <Link href={`/staff/blood/requests/${id}`} className="text-sm font-extrabold text-uiussc-green">Back to request</Link>
      <header>
        <p className="text-xs font-bold uppercase tracking-[0.18em] text-uiussc-orange">Human-reviewed matching</p>
        <h1 className="mt-2 text-3xl font-extrabold text-uiussc-charcoal">Potential Donors for {detail.request.public_reference_code}</h1>
        <p className="mt-3 max-w-3xl text-sm leading-6 text-slate-600">
          These suggestions need human review before anyone is contacted. Do not treat them as medically eligible donors.
        </p>
      </header>

      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div>
            <h2 className="text-lg font-extrabold text-uiussc-charcoal">Automated donor batch</h2>
            <p className="mt-1 text-sm text-slate-600">Creates 5 suggestions first, then 2 more at a time, up to 20 donors.</p>
          </div>
          <div className="min-w-60">
            <BloodActionForm action={requestNextBloodDonorBatchAction} submitLabel="Request Next Batch">
              <input type="hidden" name="requestId" value={id} />
            </BloodActionForm>
          </div>
        </div>
      </section>

      <section className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
        <h2 className="text-lg font-extrabold text-uiussc-charcoal">Current Donor Assignments</h2>
        <div className="mt-4 grid gap-3">
          {detail.matches.length === 0 ? (
            <p className="rounded-md bg-slate-50 p-4 text-sm text-slate-600">No donors assigned yet. Use the automated batch button to create the first reviewed list.</p>
          ) : detail.matches.map((match) => (
            <div key={match.id} className="flex flex-wrap items-center justify-between gap-3 rounded-md bg-slate-50 p-3 text-sm ring-1 ring-slate-200">
              <div>
                <p className="font-extrabold text-uiussc-charcoal">{match.blood_donor_profiles?.display_name ?? 'Donor profile'}</p>
                <p className="text-slate-600">{match.blood_donor_profiles?.blood_group ?? detail.request.blood_group} - {match.blood_donor_profiles?.area ?? 'Area unknown'}</p>
              </div>
              <span className="rounded-full bg-white px-3 py-1 text-xs font-bold text-slate-700 ring-1 ring-slate-200">{formatBloodMatchStatus(match.match_status)}</span>
            </div>
          ))}
        </div>
      </section>

      <section className="grid gap-4">
        {donors.map((donor) => (
          <article key={donor.donor_profile_id} className="rounded-md border border-slate-200 bg-white p-5 shadow-lg shadow-slate-900/5">
            <div className="flex flex-wrap items-start justify-between gap-4">
              <div>
                <h2 className="text-lg font-extrabold text-uiussc-charcoal">{donor.display_name}</h2>
                <p className="mt-2 text-sm text-slate-600">{donor.blood_group} - {donor.area ?? 'Area unknown'} - {donor.district ?? 'District unknown'}</p>
                <p className="mt-1 text-sm text-slate-600">Availability: {formatBloodAvailability(donor.availability_status)} - Last donation: {donor.self_reported_last_donation_date ?? 'not reported'}</p>
                <p className="mt-1 text-sm text-slate-600">Previous response: {donor.previous_response ? formatBloodMatchStatus(donor.previous_response) : 'No previous response'}</p>
              </div>
              <div className="min-w-72">
                <BloodActionForm action={createBloodMatchAction} submitLabel="Add as Potential Donor">
                  <input type="hidden" name="requestId" value={id} />
                  <input type="hidden" name="donorId" value={donor.donor_profile_id} />
                  <textarea name="notes" className="field text-sm" placeholder="Review note" />
                </BloodActionForm>
              </div>
            </div>
          </article>
        ))}
        {donors.length === 0 && <p className="rounded-md border border-slate-200 bg-white p-5 text-sm text-slate-600">No potential donors matched this request filter.</p>}
      </section>
    </div>
  )
}

