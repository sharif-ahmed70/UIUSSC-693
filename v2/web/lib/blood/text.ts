import type { Outcome } from './types'

// Numbers as shown on the page (kept as one function so the format can change in one place).
export const num = (n: number | string) => String(n)

export const componentText: Record<string, string> = {
  whole_blood: 'Whole blood',
  packed_red_cells: 'Red cells (RBC)',
  platelets: 'Platelets',
  plasma: 'Plasma',
}

export const requestStatusText: Record<string, string> = {
  open: 'Open',
  fulfilled: 'Blood arranged',
  closed_elsewhere: 'Arranged elsewhere',
  cancelled: 'Closed',
  expired: 'Expired',
}

export const outcomeText: Record<Outcome, string> = {
  no_answer: 'No answer',
  call_back: 'Asked me to call later',
  not_today: 'Can’t donate today',
  wrong_area: 'Can’t come to this area',
  recently_donated: 'Donated recently',
  wrong_number: 'Wrong number',
  do_not_call: 'Doesn’t want calls',
  agreed: 'Agreed to donate',
  donated: 'Donation done',
}

export const outcomeOrder: Outcome[] = [
  'no_answer', 'call_back', 'not_today', 'wrong_area',
  'recently_donated', 'wrong_number', 'do_not_call', 'agreed',
]

export const finalOutcomes: Outcome[] = ['not_today', 'wrong_area', 'recently_donated', 'wrong_number', 'do_not_call', 'donated']

// Reasons a new number cannot be opened, as the student should read them.
export const blockText: Record<string, string> = {
  outcome_pending: 'Tell us how the last call went, then the next number opens.',
  daily_limit: 'You have opened all the numbers allowed in 24 hours. Ask the blood team for help.',
  monthly_limit: 'You have reached the 30-day limit. Ask the blood team for help.',
  not_needed: 'Enough donors have agreed.',
  no_available_donor: 'No other suitable donor is free right now. Add a nearby area or ask for help.',
  request_closed: 'This request is closed.',
}

export const revealStatusText: Record<string, string> = {
  busy: 'This donor is talking to another student right now. Try another card.',
  unavailable: 'This donor can no longer be shown. The list has been refreshed.',
  retry_later: 'Wait a little longer before calling the same donor again.',
  ...blockText,
}

// Database error codes shown as instructions.
export const errorMessages: Record<string, string> = {
  AUTH_REQUIRED: 'Please log in again.',
  SERVICE_CLOSED: 'Online donor search is closed right now. Contact the blood team directly.',
  NOT_VERIFIED: 'Verify once as a UIU student first.',
  UIU_STUDENT_EMAIL_REQUIRED: 'Verification needs a login with your UIU student email. To verify another way, contact the blood team.',
  INVALID_PHONE: 'That phone number doesn’t look right. Enter an 11-digit number starting with 01.',
  STUDENT_ID_IN_USE: 'Another account is already verified with this student ID. The blood team will look into it.',
  TRIMESTER_NOT_CONFIGURED: 'This trimester’s dates are not set yet. Please tell the blood team.',
  ONE_OPEN_REQUEST: 'You already have an open request. Finish or close it before starting a new one.',
  INVALID_HOSPITAL: 'Choose a hospital from the list.',
  INVALID_NEEDED_AT: 'Choose when it is needed, within the next 14 days.',
  TOO_SOON: 'Call first. You can report “No answer” one minute after opening the number.',
  OUTCOME_FINAL: 'The result for this donor has already been reported.',
  REQUEST_CLOSED: 'This request is closed.',
  REQUEST_NOT_FOUND: 'Request not found.',
  CARD_NOT_FOUND: 'Card not found. Reload the page.',
  NOT_A_NEARBY_AREA: 'This area is not on the hospital’s nearby list.',
  NOT_AUTHORIZED: 'This page is for blood coordinators only.',
  INVALID_GRANT: 'You can grant 1 to 3 extra numbers at a time.',
  REASON_REQUIRED: 'Write a reason (at least 5 characters).',
  INVALID_LINK: 'This link has expired or is wrong. Ask the club for a new link.',
  DUPLICATE_PHONE: 'This number is already registered to another donor.',
  AREAS_REQUIRED: 'Choose at least one area first.',
  INVALID_DATE: 'Your last donation date can’t be in the future.',
}

export const errorText = (code: string) => errorMessages[code] ?? 'Something went wrong. Please try again.'

const timeFmt = new Intl.DateTimeFormat('en-GB', { hour: 'numeric', minute: '2-digit', hour12: true, timeZone: 'Asia/Dhaka' })
const dayFmt = new Intl.DateTimeFormat('en-GB', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'Asia/Dhaka' })

// "1:26 pm" in Dhaka time
export const formatTime = (iso: string | null) => (iso ? timeFmt.format(new Date(iso)).replace(/\s?(am|pm)/i, (m) => ` ${m.trim().toLowerCase()}`) : '')

// "Monday 1 December, 1:26 pm"
export const formatDateTime = (iso: string) => `${dayFmt.format(new Date(iso))}, ${formatTime(iso)}`

// +8801712345678 → 01712 345678 (so it can be dialled or copied)
export const phoneLocal = (e164: string) => {
  const local = e164.replace(/^\+88/, '')
  return `${local.slice(0, 5)} ${local.slice(5)}`
}
