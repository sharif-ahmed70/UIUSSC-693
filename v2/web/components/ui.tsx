import type { ButtonHTMLAttributes, ReactNode } from 'react'

type Tone = 'blood' | 'go' | 'plain' | 'quiet'

const tones: Record<Tone, string> = {
  blood: 'bg-blood text-white hover:bg-[#960f26] disabled:bg-[#d7a3ad]',
  go: 'bg-go text-white hover:bg-[#165c39] disabled:bg-[#9cc4ae]',
  plain: 'bg-sheet text-ink border border-line hover:border-ink disabled:text-muted',
  quiet: 'text-ink underline underline-offset-4 hover:text-blood',
}

export function Button({
  tone = 'plain', className = '', ...props
}: ButtonHTMLAttributes<HTMLButtonElement> & { tone?: Tone }) {
  return (
    <button
      {...props}
      className={`min-h-12 rounded-lg px-4 font-semibold transition-colors disabled:cursor-not-allowed ${tones[tone]} ${className}`}
    />
  )
}

export function Notice({ tone = 'wait', children }: { tone?: 'wait' | 'blood' | 'go'; children: ReactNode }) {
  const map = {
    wait: 'bg-wait-soft text-wait',
    blood: 'bg-blood-soft text-blood',
    go: 'bg-go-soft text-go',
  }
  return <p role="status" className={`rounded-lg px-4 py-3 text-[15px] ${map[tone]}`}>{children}</p>
}

export function Field({ label, hint, children }: { label: string; hint?: string; children: ReactNode }) {
  return (
    <label className="grid gap-1.5">
      <span className="font-semibold">{label}</span>
      {children}
      {hint && <span className="text-sm text-muted">{hint}</span>}
    </label>
  )
}

export const inputClass =
  'min-h-12 w-full rounded-lg border border-line bg-sheet px-3 text-ink placeholder:text-[#8b97a7] focus:border-ink focus:outline-none'

// The blood-bag style group label used on cards and the request header.
export function GroupLabel({ group, size = 'md' }: { group: string; size?: 'md' | 'lg' }) {
  const s = size === 'lg' ? 'h-20 w-20 text-3xl' : 'h-16 w-16 text-2xl'
  return (
    <span
      aria-label={`রক্তের গ্রুপ ${group}`}
      className={`grid shrink-0 place-items-center rounded-md border-2 border-blood bg-blood-soft font-bold text-blood tabular ${s}`}
    >
      {group}
    </span>
  )
}
