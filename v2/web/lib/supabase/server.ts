import { createServerClient } from '@supabase/ssr'
import { cookies } from 'next/headers'

function env() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY
  if (!url || !key) throw new Error('Missing NEXT_PUBLIC_SUPABASE_URL or NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY')
  return { url, key }
}

export async function supabaseServer() {
  const { url, key } = env()
  const store = await cookies()
  return createServerClient(url, key, {
    cookies: {
      getAll: () => store.getAll(),
      setAll: (list) => {
        try {
          list.forEach(({ name, value, options }) => store.set(name, value, options))
        } catch {
          // Called from a Server Component: the proxy refreshes cookies instead.
        }
      },
    },
  })
}

export type RpcResult<T> = { ok: true; data: T } | { ok: false; code: string }

// Calls a database function and returns its error code (e.g. TOO_SOON) instead of throwing.
export async function rpc<T>(fn: string, args: Record<string, unknown> = {}): Promise<RpcResult<T>> {
  const supabase = await supabaseServer()
  const { data, error } = await supabase.rpc(fn, args)
  if (error) return { ok: false, code: error.message || 'UNKNOWN' }
  return { ok: true, data: data as T }
}
