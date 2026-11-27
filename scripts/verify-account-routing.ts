import assert from 'node:assert/strict'
import type { AuthenticatedAccount, AccountJourneyState, AccountType } from '@/features/account/types'
import { resolveAuthenticatedDestination } from '@/features/account/routing/resolveAuthenticatedDestination'

function account(journeyState: AccountJourneyState, accountType: AccountType): AuthenticatedAccount {
  return {
    journeyState,
    authentication: { status: 'authenticated', userId: 'test-user', email: 'test@student.uiu.ac.bd' },
    verification: { officialEmail: true, emailVerified: true, phoneVerified: true },
    registration: {
      exists: accountType !== 'legacy',
      lookupStatus: 'available',
      applicationId: accountType !== 'legacy' ? 'test-application' : null,
      status: 'approved',
      type: accountType === 'legacy' || accountType === 'unknown' ? null : accountType,
      fullName: 'Test User',
      studentId: '011000000',
      department: 'Computer Science and Engineering',
    },
    account_type: accountType,
    profile: null,
    positions: [],
    departments: [],
    capabilities: [],
    staffAccess: {
      userId: 'test-user',
      email: 'test@student.uiu.ac.bd',
      profile: null,
      approvedMemberships: [],
      pendingMemberships: [],
      clubPositions: [],
      primaryClubPosition: null,
      platformRoles: [],
      primaryMembership: null,
      recommendedDestination: '/staff/onboarding',
    },
  }
}

assert.equal(resolveAuthenticatedDestination(account('registration_phone_verification', 'ui_student')), '/register')
assert.equal(resolveAuthenticatedDestination(account('panel_approval_pending', 'panel_member')), '/panel/pending')
assert.equal(resolveAuthenticatedDestination(account('uiu_student_active', 'ui_student')), '/student/dashboard')
assert.equal(resolveAuthenticatedDestination(account('uiu_student_active', 'ui_student'), '/staff'), '/student/dashboard')
assert.equal(resolveAuthenticatedDestination(account('uiu_student_active', 'ui_student'), '/notifications'), '/student/dashboard')
assert.equal(resolveAuthenticatedDestination(account('uiu_student_active', 'ui_student'), '/blood/request'), '/blood/request')
assert.equal(resolveAuthenticatedDestination(account('general_member_active', 'general_member')), '/member/dashboard')
assert.equal(resolveAuthenticatedDestination(account('general_member_active', 'general_member'), '/staff/tasks'), '/member/dashboard')
assert.equal(resolveAuthenticatedDestination(account('general_member_active', 'general_member'), '/notifications'), '/member/dashboard')
assert.equal(resolveAuthenticatedDestination(account('general_member_active', 'general_member'), '/blood/request'), '/blood/request')
assert.equal(resolveAuthenticatedDestination(account('approved_without_staff_access', 'legacy')), '/member/dashboard')
assert.equal(resolveAuthenticatedDestination(account('approved_without_staff_access', 'legacy'), '/member/dashboard'), '/member/dashboard')
assert.equal(resolveAuthenticatedDestination(account('panel_member_active', 'panel_member')), '/staff')
assert.equal(resolveAuthenticatedDestination(account('panel_member_active', 'panel_member'), '/notifications'), '/notifications')
assert.equal(resolveAuthenticatedDestination(account('panel_member_active', 'panel_member'), '/blood/request'), '/blood/request')
assert.equal(resolveAuthenticatedDestination(account('legacy_onboarding', 'legacy')), '/staff/onboarding')
assert.equal(resolveAuthenticatedDestination(account('email_not_allowed', 'unknown')), '/auth/invalid-account')

console.log('Phase 3A.1 account routing verified.')
