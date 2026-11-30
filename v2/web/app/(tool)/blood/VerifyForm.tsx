'use client'

import { useActionState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { verifyStudent, type FormState } from './actions'

export function VerifyForm({ email }: { email: string }) {
  const [state, action, pending] = useActionState<FormState, FormData>(verifyStudent, {})
  return (
    <form action={action} className="grid gap-4">
      <p className="text-[15px] text-muted">
        One verification lasts until the end of this trimester. Logged in as: <span className="text-ink">{email}</span>
      </p>
      <Field label="Full name">
        <input id="full_name" name="full_name" required minLength={2} maxLength={120} autoComplete="name" className={inputClass} />
      </Field>
      <Field label="Student ID">
        <input id="student_id" name="student_id" required inputMode="numeric" pattern="[0-9]{6,12}" className={`${inputClass} tabular`} />
      </Field>
      <Field label="Your phone number" hint="Only the blood team will call you, if needed. No donor will see this number.">
        <input id="phone" name="phone" required inputMode="tel" autoComplete="tel" placeholder="01XXXXXXXXX" className={`${inputClass} tabular`} />
      </Field>
      {state.error && <Notice tone="blood">{state.error}</Notice>}
      <Button tone="blood" type="submit" disabled={pending}>{pending ? 'Verifying…' : 'Verify'}</Button>
    </form>
  )
}
