import { rpc } from '@/lib/supabase/server'

// The self-service switch lives in the database (blood_self_service_open). Fail closed:
// if the check itself fails, behave as if the service were off.
export async function bloodServiceOpen() {
  const res = await rpc<boolean>('blood_service_open')
  return res.ok && res.data === true
}
