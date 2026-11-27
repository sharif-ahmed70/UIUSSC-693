export default function ImpactLoading(){
  return <div className="space-y-5" aria-busy="true" aria-label="Loading impact analytics"><div className="h-24 animate-pulse rounded-md bg-slate-200" /><div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">{Array.from({ length: 6 }, (_, index) => <div key={index} className="h-28 animate-pulse rounded-md bg-slate-200" />)}</div><div className="h-80 animate-pulse rounded-md bg-slate-200" /></div>
}

