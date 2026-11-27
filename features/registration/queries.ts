import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { RegistrationContext, RegistrationOption } from './types'

export async function getRegistrationOptions(): Promise<{
  positions: RegistrationOption[]
  departments: RegistrationOption[]
}> {
  const supabase = await createServerSupabaseClient()
  const [{ data: positions }, { data: departments }] = await Promise.all([
    supabase
      .from('club_positions')
      .select('id,name,registration_department_id')
      .eq('status', 'active')
      .eq('panel_registration_enabled', true)
      .order('display_order', { ascending: true }),
    supabase
      .from('club_departments')
      .select('id,name')
      .eq('status', 'active')
      .order('display_order', { ascending: true }),
  ])

  return {
    positions: (positions ?? []).map((position) => ({
      value: position.id,
      label: position.name,
      departmentId: position.registration_department_id,
      departmentLabel: departments?.find((department) => department.id === position.registration_department_id)?.name ?? null,
    })),
    departments: (departments ?? []).map((department) => ({ value: department.id, label: department.name })),
  }
}

export async function getRegistrationContext(): Promise<RegistrationContext> {
  const supabase = await createServerSupabaseClient()
  const { data: userData } = await supabase.auth.getUser()
  const user = userData.user

  if(!user){
    return {
      isAuthenticated: false,
      email: null,
      emailVerified: false,
      phone: null,
      phoneVerified: false,
      application: null,
      profile: null,
    }
  }

  const [{ data: application }, { data: profile }] = await Promise.all([
    supabase
      .from('membership_applications')
      .select('id,status,registration_type,phone')
      .eq('auth_user_id', user.id)
      .not('registration_type', 'is', null)
      .order('submitted_at', { ascending: false })
      .limit(1)
      .maybeSingle(),
    supabase
      .from('volunteer_profiles')
      .select('id,member_category,account_status')
      .eq('auth_user_id', user.id)
      .maybeSingle(),
  ])

  return {
    isAuthenticated: true,
    email: user.email ?? null,
    emailVerified: Boolean(user.email_confirmed_at),
    phone: user.phone ?? application?.phone ?? null,
    phoneVerified: Boolean(user.phone_confirmed_at),
    application: application?.registration_type
      ? {
          id: application.id,
          status: application.status,
          registrationType: application.registration_type as 'ui_student' | 'general_member' | 'panel_member',
          phone: application.phone,
        }
      : null,
    profile: profile
      ? {
          id: profile.id,
          memberCategory: profile.member_category,
          accountStatus: profile.account_status,
        }
      : null,
  }
}
