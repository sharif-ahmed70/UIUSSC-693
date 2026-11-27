export default function AttendanceLoading(){
  return (
    <div className="space-y-4" role="status" aria-label="Loading attendance operations">
      <div className="h-32 animate-pulse rounded-md bg-slate-200" />
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {[0, 1, 2, 3].map((item) => <div key={item} className="h-24 animate-pulse rounded-md bg-slate-200" />)}
      </div>
      <div className="h-96 animate-pulse rounded-md bg-slate-200" />
      <span className="sr-only">Loading attendance operations</span>
    </div>
  )
}
