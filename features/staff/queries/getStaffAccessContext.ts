import 'server-only'

import { getDepartmentDestination } from '@/features/departments/getDepartmentDestination'
import type {
  AccountStatus,
  DepartmentRole,
  MembershipStatus,
  OnboardingStatus,
  PlatformRole,
  StaffAccessContext,
  StaffClubPosition,
  StaffMembership,
} from '@/features/staff/types'
import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { User } from '@supabase/supabase-js'

type ServerSupabaseClient = Awaited<ReturnType<typeof createServerSupabaseClient>>

type ProfileRow = {
  id: string
  auth_user_id: string
  full_name: string
  member_category: string | null
  student_id: string | null
  email: string
  phone: string | null
  academic_department: string | null
  trimester: string | null
  blood_group: string | null
  profile_photo_path: string | null
  joined_at: string | null
  account_status: string
  onboarding_status: string
  primary_department_id: string | null
}

type MembershipRow = {
  id: string
  volunteer_profile_id: string
  department_id: string
  department_role: string
  membership_status: string
  is_primary: boolean
  requested_at: string
  approved_at: string | null
}

type DepartmentRow = {
  id: string
  name: string
  slug: string
  short_description: string | null
}

type ClubPositionRow = {
  id: string
  volunteer_profile_id: string
  club_position_id: string
  status: string
  is_primary: boolean
  term_start: string
  term_end: string | null
}

type PositionRow = {
  id: string
  name: string
  slug: string
  is_core_panel: boolean
}

function emptyContext(): StaffAccessContext {
  return {
    userId: null,
    email: null,
    profile: null,
    approvedMemberships: [],
    pendingMemberships: [],
    clubPositions: [],
    primaryClubPosition: null,
    platformRoles: [],
    primaryMembership: null,
    recommendedDestination: '/login',
  }
}

function toMembership(row: MembershipRow, department: DepartmentRow): StaffMembership {
  return {
    id: row.id,
    status: row.membership_status as MembershipStatus,
    role: row.department_role as DepartmentRole,
    isPrimary: row.is_primary,
    requestedAt: row.requested_at,
    approvedAt: row.approved_at,
    department: {
      id: department.id,
      name: department.name,
      slug: department.slug,
      shortDescription: department.short_description,
    },
  }
}

export async function getStaffAccessContext(options?: {
  supabase?: ServerSupabaseClient
  user?: User | null
}): Promise<StaffAccessContext> {
  const supabase = options?.supabase ?? await createServerSupabaseClient()
  let user = options?.user

  if (user === undefined) {
    const { data: userData, error: userError } = await supabase.auth.getUser()
    user = userError ? null : userData.user
  }

  if (!user) {
    return emptyContext()
  }
  const { data: profile } = await supabase
    .from('volunteer_profiles')
    .select('id, auth_user_id, full_name, member_category, student_id, email, phone, academic_department, trimester, blood_group, profile_photo_path, joined_at, account_status, onboarding_status, primary_department_id')
    .eq('auth_user_id', user.id)
    .maybeSingle<ProfileRow>()

  if (!profile) {
    return {
      ...emptyContext(),
      userId: user.id,
      email: user.email ?? null,
      recommendedDestination: '/staff/onboarding',
    }
  }

  const [{ data: memberships }, { data: roles }, { data: clubPositions }] = await Promise.all([
    supabase
      .from('volunteer_department_memberships')
      .select('id, volunteer_profile_id, department_id, department_role, membership_status, is_primary, requested_at, approved_at')
      .eq('volunteer_profile_id', profile.id),
    supabase
      .from('volunteer_platform_roles')
      .select('role')
      .eq('volunteer_profile_id', profile.id)
      .eq('status', 'active'),
    supabase
      .from('volunteer_club_positions')
      .select('id, volunteer_profile_id, club_position_id, status, is_primary, term_start, term_end')
      .eq('volunteer_profile_id', profile.id)
      .eq('status', 'active'),
  ])

  const membershipRows = (memberships ?? []) as MembershipRow[]
  const departmentIds = Array.from(new Set(membershipRows.map((membership) => membership.department_id)))
  const { data: departments } = departmentIds.length
    ? await supabase
        .from('club_departments')
        .select('id, name, slug, short_description')
        .in('id', departmentIds)
    : { data: [] }

  const departmentById = new Map((departments as DepartmentRow[] | null ?? []).map((department) => [department.id, department]))
  const safeMemberships = membershipRows
    .map((membership) => {
      const department = departmentById.get(membership.department_id)
      return department ? toMembership(membership, department) : null
    })
    .filter((membership): membership is StaffMembership => membership !== null)

  const approvedMemberships = safeMemberships.filter((membership) => membership.status === 'approved')
  const pendingMemberships = safeMemberships.filter((membership) => membership.status === 'requested' || membership.status === 'under_review')
  const primaryMembership =
    approvedMemberships.find((membership) => membership.isPrimary) ??
    approvedMemberships.find((membership) => membership.department.id === profile.primary_department_id) ??
    approvedMemberships[0] ??
    null
  const platformRoles = ((roles ?? []) as { role: string }[]).map((role) => role.role as PlatformRole)
  const clubPositionRows = (clubPositions ?? []) as ClubPositionRow[]
  const positionIds = Array.from(new Set(clubPositionRows.map((position) => position.club_position_id)))
  const { data: positions } = positionIds.length
    ? await supabase
        .from('club_positions')
        .select('id, name, slug, is_core_panel')
        .in('id', positionIds)
    : { data: [] }
  const positionById = new Map((positions as PositionRow[] | null ?? []).map((position) => [position.id, position]))
  const safeClubPositions: StaffClubPosition[] = clubPositionRows
    .map((assignment) => {
      const position = positionById.get(assignment.club_position_id)
      return position
        ? {
            id: assignment.id,
            status: assignment.status,
            isPrimary: assignment.is_primary,
            termStart: assignment.term_start,
            termEnd: assignment.term_end,
            position: {
              id: position.id,
              name: position.name,
              slug: position.slug,
              isCorePanel: position.is_core_panel,
            },
          }
        : null
    })
    .filter((assignment): assignment is StaffClubPosition => assignment !== null)
  const primaryClubPosition = safeClubPositions.find((position) => position.isPrimary) ?? safeClubPositions[0] ?? null

  let recommendedDestination = '/staff/onboarding'

  if (profile.onboarding_status === 'submitted' || profile.onboarding_status === 'under_review') {
    recommendedDestination = '/staff/pending'
  } else if (
    profile.account_status === 'rejected' ||
    profile.account_status === 'suspended' ||
    profile.account_status === 'archived' ||
    profile.onboarding_status === 'rejected'
  ) {
    recommendedDestination = '/staff/access-status'
  } else if (platformRoles.includes('super_admin') || safeClubPositions.length > 0) {
    recommendedDestination = '/staff'
  } else if (profile.account_status === 'approved' && profile.onboarding_status === 'approved' && approvedMemberships.length === 1) {
    recommendedDestination = getDepartmentDestination(approvedMemberships[0].department.slug)
  } else if (profile.account_status === 'approved' && profile.onboarding_status === 'approved' && approvedMemberships.length > 1) {
    recommendedDestination = '/staff'
  } else if (profile.account_status === 'approved' && approvedMemberships.length === 0) {
    recommendedDestination = '/staff/no-access'
  }

  return {
    userId: user.id,
    email: user.email ?? profile.email,
    profile: {
      id: profile.id,
      fullName: profile.full_name,
      memberCategory: profile.member_category === 'general_member' || profile.member_category === 'panel_member'
        ? profile.member_category
        : null,
      studentId: profile.student_id,
      email: profile.email,
      phone: profile.phone,
      academicDepartment: profile.academic_department,
      trimester: profile.trimester,
      bloodGroup: profile.blood_group,
      profilePhotoUrl: profile.profile_photo_path,
      joinedAt: profile.joined_at,
      accountStatus: profile.account_status as AccountStatus,
      onboardingStatus: profile.onboarding_status as OnboardingStatus,
      primaryDepartmentId: profile.primary_department_id,
    },
    approvedMemberships,
    pendingMemberships,
    clubPositions: safeClubPositions,
    primaryClubPosition,
    platformRoles,
    primaryMembership,
    recommendedDestination,
  }
}
