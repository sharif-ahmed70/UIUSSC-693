import { redirect } from 'next/navigation'
import { rpc, supabaseServer } from '@/lib/supabase/server'

// Sends signed-out visitors to login; returns false for signed-in people without the editor role.
export async function requireEditor(next: string) {
  const supabase = await supabaseServer()
  const { data: { user } } = await supabase.auth.getUser()
  if (!user) redirect(`/login?next=${encodeURIComponent(next)}`)
  const res = await rpc<boolean>('is_content_editor')
  return { supabase, isEditor: res.ok && res.data === true }
}
