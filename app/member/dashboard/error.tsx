'use client'

export default function MemberDashboardError({ reset }: { error: Error & { digest?: string }; reset: () => void }){
  return (
    <main className="bg-uiussc-ivory py-16">
      <div className="mx-auto max-w-xl px-4 text-center sm:px-6">
        <p className="text-xs font-bold uppercase text-red-700">Member dashboard</p>
        <h1 className="mt-2 text-3xl font-extrabold text-uiussc-navy">Your dashboard could not be loaded</h1>
        <p className="mt-3 text-sm leading-6 text-slate-600">Your account is safe. Try loading the dashboard again.</p>
        <button type="button" onClick={reset} className="mt-6 rounded-md bg-uiussc-navy px-5 py-3 text-sm font-bold text-white transition hover:bg-uiussc-green focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-green/20">Try again</button>
      </div>
    </main>
  )
}
