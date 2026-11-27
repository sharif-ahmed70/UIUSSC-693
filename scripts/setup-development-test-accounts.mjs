import { execFileSync } from 'node:child_process'
import { writeFileSync, unlinkSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { createClient } from '@supabase/supabase-js'

if(process.env.UIUSSC_ENABLE_DEV_TEST_ACCOUNTS !== 'true' || process.env.UIUSSC_ENVIRONMENT !== 'development'){
  throw new Error('Development test account setup is disabled.')
}

const url = required('NEXT_PUBLIC_SUPABASE_URL')
const serviceKey = required('SUPABASE_SERVICE_ROLE_KEY')
const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } })
const worker = join(process.cwd(), 'scripts', 'provision-development-test-accounts.mjs')

tryRunWorker()
await alignPendingTestPhones()

if(!tryRunWorker()){
  await approvePendingVolunteerHead()
}

tryRunWorker({ output: true })

function tryRunWorker({ output = false } = {}){
  try {
    const result = execFileSync(process.execPath, [worker], { cwd: process.cwd(), env: process.env, stdio: output ? 'inherit' : 'pipe', encoding: 'utf8' })
    if(output && result) process.stdout.write(result)
  } catch (error) {
    if(output) throw error
    return false
  }
  return true
}

async function alignPendingTestPhones(){
  const { data: listed, error: listError } = await admin.auth.admin.listUsers({ perPage: 1000 })
  if(listError) throw new Error(`Could not list development Auth users: ${listError.message}`)

  for(const email of ['test.volunteer.head@uiu.ac.bd', 'test.student@uiu.ac.bd']){
    const user = listed.users.find((item) => item.email === email)
    if(!user) continue
    if(user.user_metadata?.is_test_account !== true || !user.phone) throw new Error(`Refusing to update non-test or unverified user ${email}.`)
    const { error } = await admin.from('membership_applications').update({ phone: user.phone }).eq('auth_user_id', user.id).eq('status', 'pending_verification')
    if(error) throw new Error(`Could not align development registration phone for ${email}: ${error.message}`)
  }
}

async function approvePendingVolunteerHead(){
  const { data: application, error } = await admin
    .from('membership_applications')
    .select('id,status')
    .eq('email', 'test.volunteer.head@uiu.ac.bd')
    .single()
  if(error || !application) throw new Error(`Volunteer Head test application unavailable: ${error?.message ?? 'not found'}`)
  if(application.status === 'approved') return
  if(application.status !== 'pending_panel_approval') throw new Error(`Volunteer Head test application is ${application.status}.`)

  const sql = `do $$
declare v_actor_auth_user_id uuid;
begin
  select profile.auth_user_id into v_actor_auth_user_id
  from public.volunteer_platform_roles role_assignment
  join public.volunteer_profiles profile on profile.id = role_assignment.volunteer_profile_id
  where role_assignment.role = 'super_admin'
    and role_assignment.status = 'active'
    and profile.account_status = 'approved'
    and profile.archived_at is null
  order by role_assignment.assigned_at limit 1;
  if v_actor_auth_user_id is null then raise exception 'Development provisioning requires an active Super Admin actor'; end if;
  perform set_config('request.jwt.claim.sub', v_actor_auth_user_id::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform public.review_panel_member_registration('${application.id}'::uuid, 'approved', 'Development-only test account provisioning');
end;
$$;`
  const file = join(tmpdir(), `uiussc-dev-approval-${application.id}.sql`)
  writeFileSync(file, sql, { encoding: 'utf8', mode: 0o600 })
  try {
    if(process.platform === 'win32'){
      execFileSync('cmd.exe', ['/d', '/s', '/c', 'npx.cmd', 'supabase@latest', 'db', 'query', '--linked', '--file', file], { cwd: process.cwd(), stdio: 'pipe' })
    } else {
      execFileSync('npx', ['supabase@latest', 'db', 'query', '--linked', '--file', file], { cwd: process.cwd(), stdio: 'pipe' })
    }
  } finally {
    unlinkSync(file)
  }
}

function required(name){
  const value = process.env[name]
  if(!value) throw new Error(`${name} is required.`)
  return value
}
