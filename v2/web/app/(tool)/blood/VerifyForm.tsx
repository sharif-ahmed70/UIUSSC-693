'use client'

import { useActionState } from 'react'
import { Button, Field, Notice, inputClass } from '@/components/ui'
import { verifyStudent, type FormState } from './actions'

export function VerifyForm({ email }: { email: string }) {
  const [state, action, pending] = useActionState<FormState, FormData>(verifyStudent, {})
  return (
    <form action={action} className="grid gap-4">
      <p className="text-[15px] text-muted">
        একবার যাচাই করলে এই ট্রাইমেস্টারের শেষ পর্যন্ত চলবে। লগইন করা ইমেইল: <span className="text-ink">{email}</span>
      </p>
      <Field label="পুরো নাম">
        <input id="full_name" name="full_name" required minLength={2} maxLength={120} autoComplete="name" className={inputClass} />
      </Field>
      <Field label="স্টুডেন্ট আইডি">
        <input id="student_id" name="student_id" required inputMode="numeric" pattern="[0-9]{6,12}" className={`${inputClass} tabular`} />
      </Field>
      <Field label="আপনার ফোন নম্বর" hint="শুধু ব্লাড টিম দরকার হলে আপনাকে কল করবে। কোনো ডোনার এই নম্বর দেখবেন না।">
        <input id="phone" name="phone" required inputMode="tel" autoComplete="tel" placeholder="01XXXXXXXXX" className={`${inputClass} tabular`} />
      </Field>
      {state.error && <Notice tone="blood">{state.error}</Notice>}
      <Button tone="blood" type="submit" disabled={pending}>{pending ? 'যাচাই হচ্ছে…' : 'যাচাই করুন'}</Button>
    </form>
  )
}
