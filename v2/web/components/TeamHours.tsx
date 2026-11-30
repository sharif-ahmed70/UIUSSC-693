// What a student sees about the blood team's availability. Server-rendered from Dhaka time.
export function TeamHours({ always = false }: { always?: boolean }) {
  const hours = process.env.NEXT_PUBLIC_BLOOD_TEAM_HOURS ?? '9 am to 11 pm'
  const hour = Number(new Intl.DateTimeFormat('en-GB', { hour: 'numeric', hourCycle: 'h23', timeZone: 'Asia/Dhaka' }).format(new Date()))
  const offline = hour < 9 || hour >= 23
  if (!offline && !always) return null
  return (
    <div className="grid gap-2 rounded-xl border border-line bg-sheet p-4 text-[15px]">
      <p className="font-semibold">
        {offline
          ? `The blood team is offline now. They usually respond from ${hours}.`
          : `The blood team usually responds from ${hours}.`}
      </p>
      {offline && (
        <ul className="grid list-disc gap-1 pl-5 text-muted">
          <li>Your request is saved. The team will see it first when they are back.</li>
          <li>Adding a nearby area can bring new donors.</li>
          <li>Call back anyone who asked you to call later.</li>
          <li>Also contact the hospital’s own blood bank.</li>
        </ul>
      )}
    </div>
  )
}
