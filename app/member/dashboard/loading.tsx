export default function MemberDashboardLoading(){
  return (
    <main className="bg-uiussc-ivory py-8 sm:py-10" aria-busy="true" aria-label="Loading member dashboard">
      <div className="mx-auto max-w-6xl space-y-8 px-4 sm:px-6">
        <div className="h-64 animate-pulse rounded-lg bg-slate-300" />
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {Array.from({ length: 4 }, (_, index) => <div key={index} className="h-28 animate-pulse rounded-lg bg-slate-200" />)}
        </div>
        <div className="grid gap-5 lg:grid-cols-3">
          {Array.from({ length: 3 }, (_, index) => <div key={index} className="h-64 animate-pulse rounded-lg bg-slate-200" />)}
        </div>
        <p className="sr-only">Loading your membership information.</p>
      </div>
    </main>
  )
}
