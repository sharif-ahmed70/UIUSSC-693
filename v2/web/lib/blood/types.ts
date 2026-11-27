export type CardState = 'available' | 'locked' | 'busy' | 'opened'

export type Outcome =
  | 'no_answer' | 'call_back' | 'not_today' | 'wrong_area' | 'recently_donated'
  | 'wrong_number' | 'do_not_call' | 'agreed' | 'donated'

export type Card = {
  card_id: string
  position: number
  blood_group: string
  matching_areas: string[]
  last_donation_hint: 'unknown' | 'over_4_months' | 'within_4_months'
  shared_hint: 'never' | 'over_30_days' | 'within_30_days' | 'opened_by_you'
  state: CardState
  opened: null | {
    reveal_id: string
    outcome: Outcome | null
    outcome_at: string | null
    callback_at: string | null
    retry_at: string | null
    hold_expires_at: string | null
  }
}

export type Snapshot = {
  request: {
    id: string
    ref: string
    blood_group: string
    component: 'whole_blood' | 'packed_red_cells' | 'platelets' | 'plasma'
    units_needed: number
    needed_at: string
    status: 'open' | 'fulfilled' | 'closed_elsewhere' | 'cancelled' | 'expired'
    hospital: string
    area_id: string
    areas: { id: string; name_bn: string; added_by: string }[]
    help_requested_at: string | null
    close_reason: string | null
  }
  progress: { agreed: number; donated: number; still_needed: number }
  quota: { daily_limit: number; daily_used: number; monthly_limit: number; monthly_used: number }
  next_reveal: { allowed: boolean; reason: string | null }
  nearby_areas: { id: string; name_bn: string }[]
  cards: Card[]
}

export type RevealResult =
  | { status: 'ok'; reveal_id: string; counted: boolean; first_name: string; phone: string; hold_expires_at: string }
  | { status: Exclude<string, 'ok'>; retry_at?: string }

export type MyStatus = {
  signed_in: boolean
  student_email: boolean
  verified: boolean
  valid_until: string | null
  suspended: boolean
  roles: string[]
}
