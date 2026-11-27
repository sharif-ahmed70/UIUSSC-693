// What a student sees about the blood team's availability. Server-rendered from Dhaka time.
export function TeamHours({ always = false }: { always?: boolean }) {
  const hours = process.env.NEXT_PUBLIC_BLOOD_TEAM_HOURS ?? 'সকাল ৯টা থেকে রাত ১১টা'
  const hour = Number(new Intl.DateTimeFormat('en-GB', { hour: 'numeric', hourCycle: 'h23', timeZone: 'Asia/Dhaka' }).format(new Date()))
  const offline = hour < 9 || hour >= 23
  if (!offline && !always) return null
  return (
    <div className="grid gap-2 rounded-xl border border-line bg-sheet p-4 text-[15px]">
      <p className="font-semibold">
        {offline
          ? `ব্লাড টিম এখন অনলাইনে নেই। সাধারণত ${hours} সাড়া দেওয়া হয়।`
          : `ব্লাড টিম সাধারণত ${hours} সাড়া দেয়।`}
      </p>
      {offline && (
        <ul className="grid list-disc gap-1 pl-5 text-muted">
          <li>আপনার রিকোয়েস্ট সংরক্ষিত আছে। টিম ফিরলেই আগে এটা দেখবে।</li>
          <li>কাছাকাছি এলাকা যোগ করলে নতুন ডোনার আসতে পারে।</li>
          <li>যিনি পরে কল করতে বলেছেন, তাঁকে আবার কল করুন।</li>
          <li>হাসপাতালের নিজস্ব ব্লাড ব্যাংকেও যোগাযোগ করুন।</li>
        </ul>
      )}
    </div>
  )
}
