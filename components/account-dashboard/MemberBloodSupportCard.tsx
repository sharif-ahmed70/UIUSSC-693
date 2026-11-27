import Link from 'next/link'

export default function MemberBloodSupportCard(){
  return (
    <section className="rounded-lg border border-red-200 bg-red-50 p-6" aria-labelledby="member-blood-support-heading">
      <p className="text-xs font-bold uppercase text-red-700">UIUSSC Blood Support</p>
      <div className="mt-2 flex flex-wrap items-center justify-between gap-5">
        <div>
          <h2 id="member-blood-support-heading" className="text-2xl font-extrabold text-uiussc-navy">Need Blood?</h2>
          <p className="mt-2 max-w-2xl text-sm leading-6 text-slate-600">Submit a verified request for private review by the Blood Department. Donor and matching information stays restricted.</p>
        </div>
        <Link href="/blood/request" className="inline-flex min-h-11 items-center rounded-md bg-red-700 px-5 py-3 text-sm font-bold text-white transition hover:bg-red-800 focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-red-200">Submit Blood Request</Link>
      </div>
    </section>
  )
}
