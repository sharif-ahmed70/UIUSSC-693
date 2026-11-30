import { getSettings } from '@/lib/content'
import { TeamHours } from '@/components/TeamHours'

// Shown while self-service is switched off (private.settings blood_self_service_open = false).
// The page still answers "I need blood, what now?" with a way to reach a person.
export async function BloodClosed() {
  const site = await getSettings()
  const phone = site.contact_phone?.trim()
  const email = site.contact_email?.trim()
  const facebook = site.facebook_url?.trim()

  return (
    <section className="grid gap-6">
      <div className="grid gap-2">
        <h1 className="text-3xl font-bold">Need blood?</h1>
        <p className="text-muted">Contact the club’s blood team directly. Tell them the blood group, how many bags, which hospital and when, and they will start looking.</p>
      </div>

      <div className="grid gap-3">
        {phone && (
          <a href={`tel:${phone.replace(/[^0-9+]/g, '')}`}
            className="flex min-h-14 flex-wrap items-center justify-center gap-x-1.5 rounded-lg bg-blood px-4 text-lg font-semibold text-white">
            Call: <span className="tabular">{phone}</span>
          </a>
        )}
        {facebook && (
          <a href={facebook} rel="noopener"
            className="grid min-h-12 place-items-center rounded-lg border border-line bg-sheet font-semibold">
            Message us on Facebook
          </a>
        )}
        {email && (
          <a href={`mailto:${email}`} className="flex min-h-12 flex-wrap items-center justify-center gap-x-1.5 rounded-lg border border-line bg-sheet px-4 font-semibold">
            Email: <span className="break-all">{email}</span>
          </a>
        )}
      </div>

      <TeamHours always />

      <div className="grid gap-2 rounded-xl bg-sheet p-5 text-[15px]">
        <p className="font-semibold">While you wait, also</p>
        <ul className="grid list-disc gap-1 pl-5 text-muted">
          <li>Ask the blood bank of the hospital where the patient is admitted.</li>
          <li>Ask family and friends if anyone has the same blood group.</li>
          <li>If a life is at risk, call 999 now. We are not an emergency medical service.</li>
        </ul>
      </div>

      <p className="text-[15px] text-muted">
        An online service where current UIU students can find and call donors themselves is coming soon.
      </p>
    </section>
  )
}
