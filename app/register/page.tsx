import Link from 'next/link'
import RegistrationForm from '@/components/forms/RegistrationForm'
import RegistrationVerificationForm from '@/components/forms/RegistrationVerificationForm'
import { getRegistrationContext, getRegistrationOptions } from '@/features/registration/queries'

export const metadata = {
  title: 'Register | UIUSSC',
  description: 'Create a verified UIUSSC member account using your official UIU email.',
}

export default async function RegisterPage(){
  const [context, options] = await Promise.all([
    getRegistrationContext(),
    getRegistrationOptions(),
  ])

  return (
    <div className="bg-uiussc-ivory py-10 sm:py-14">
      <div className="mx-auto max-w-4xl px-4 sm:px-6">
        <div className="mb-8 max-w-2xl">
          <p className="text-xs font-bold uppercase tracking-[0.18em] text-uiussc-orange">Verified membership</p>
          <h1 className="mt-3 text-3xl font-extrabold leading-tight text-uiussc-charcoal sm:text-4xl">Create your UIUSSC account</h1>
          <p className="mt-3 leading-7 text-slate-600">Use your official UIU email. Email and phone verification protect member identity and existing club records.</p>
        </div>

        {!context.isAuthenticated && (
          <RegistrationForm positions={options.positions} />
        )}

        {context.isAuthenticated && !context.application && (
          <StatusPanel
            title="No registration request found"
            description="This signed-in account was created through an existing staff workflow. Continue to the staff area instead of creating a duplicate profile."
            href="/staff"
            linkLabel="Continue to staff area"
          />
        )}

        {context.application?.status === 'pending_verification' && context.application.phone && (
          <RegistrationVerificationForm
            phone={context.application.phone}
            phoneVerified={context.phoneVerified}
            allowProfilePhoto={context.application.registrationType !== 'ui_student'}
          />
        )}

        {context.application?.status === 'pending_panel_approval' && (
          <StatusPanel
            title="Panel request submitted"
            description="Your email and phone are verified. Your requested panel position is pending approval; no panel permission has been assigned."
            href="/panel/pending"
            linkLabel="View approval status"
          />
        )}

        {context.application?.status === 'approved' && (
          <StatusPanel
            title="Registration complete"
            description={context.application.registrationType === 'panel_member'
              ? 'Your Panel Member request was approved. Access is based on your official position and approved department membership.'
              : context.application.registrationType === 'general_member'
                ? 'Your verified General Member profile is active. No operational permission was assigned automatically.'
                : 'Your verified UIU Student account is active. You can follow club activities without operational access.'}
            href={context.application.registrationType === 'panel_member'
              ? '/staff'
              : context.application.registrationType === 'general_member'
                ? '/member/dashboard'
                : '/student/dashboard'}
            linkLabel={context.application.registrationType === 'panel_member'
              ? 'Open staff workspace'
              : 'Open dashboard'}
          />
        )}

        {context.application?.status === 'rejected' && (
          <StatusPanel
            title="Panel request reviewed"
            description="Your Panel Member request was not approved. No position, department membership, or staff access was granted."
            href="/"
            linkLabel="Return to home"
          />
        )}
      </div>
    </div>
  )
}

function StatusPanel({ title, description, href, linkLabel }: {
  title: string
  description: string
  href: string
  linkLabel: string
}){
  return (
    <div className="rounded-md border border-emerald-200 bg-white p-6 shadow-xl shadow-slate-900/5 sm:p-8">
      <h2 className="text-2xl font-extrabold text-uiussc-charcoal">{title}</h2>
      <p className="mt-3 max-w-2xl leading-7 text-slate-600">{description}</p>
      <Link href={href} className="mt-6 inline-flex min-h-11 items-center rounded-md bg-uiussc-navy px-5 py-2.5 text-sm font-bold text-white transition hover:bg-uiussc-charcoal focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-uiussc-orange/25">
        {linkLabel}
      </Link>
    </div>
  )
}
