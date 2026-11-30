'use client'

import { useActionState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { sendCode, verifyCode, type LoginState } from './actions'

export function LoginForm({ next }: { next: string }) {
  const [state, action, pending] = useActionState(
    async (prev: LoginState, form: FormData) => (prev.step === 'email' ? sendCode(prev, form) : verifyCode(prev, form)),
    { step: 'email', email: '' } as LoginState,
  )

  return (
    <form action={action} className="grid gap-4">
      <input type="hidden" name="next" value={next} />
      {state.checked && <input type="hidden" name="checked" value={state.checked} />}
      {state.step === 'email' ? (
        <Field label="Email" hint="For the blood service, use your UIU email, e.g. name2620001@bscse.uiu.ac.bd or @bba.uiu.ac.bd.">
          <input
            id="email" name="email" type="text" inputMode="email" autoComplete="email" autoCapitalize="none"
            spellCheck={false} required
            key={state.email} defaultValue={state.email} className={inputClass} placeholder="name2620001@bscse.uiu.ac.bd"
          />
        </Field>
      ) : (
        <>
          {state.info && <Notice tone="go">{state.info}</Notice>}
          <Field label="Code from your email">
            <input
              id="code" name="code" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]*" maxLength={6}
              required autoFocus className={`${inputClass} text-center text-2xl tracking-[0.4em] tabular`}
            />
          </Field>
        </>
      )}
      {state.error && <Notice tone="blood">{state.error}</Notice>}
      <Button tone="blood" type="submit" disabled={pending}>
        {pending ? 'Please wait…' : state.step === 'email' ? 'Send code' : 'Log in'}
      </Button>
      {state.step === 'code' && (
        <Button tone="quiet" type="submit" name="intent" value="back" formNoValidate>Use a different email</Button>
      )}
    </form>
  )
}
