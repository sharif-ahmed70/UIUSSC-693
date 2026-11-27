import 'server-only'

import { createServerSupabaseClient } from '@/lib/supabase/server'
import type { ImpactAnalyticsData, ImpactDashboardFilters, ImpactEventDetail } from './analytics-types'

type RpcClient = {
  rpc: (name: string, args?: Record<string, unknown>) => PromiseLike<{ data: unknown; error: { code?: string; message?: string } | null }>
}

export async function getImpactAnalytics(filters: ImpactDashboardFilters, audit = true): Promise<ImpactAnalyticsData | null> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const [dashboardResult, categoryResult] = await Promise.all([
    rpc.rpc('get_impact_dashboard', {
      p_year: filters.year, p_month: filters.month, p_category_id: filters.categoryId, p_status: filters.status,
    }),
    rpc.rpc('get_impact_category_options'),
  ])
  if(dashboardResult.error || categoryResult.error){
    console.error('[impact-analytics] dashboard query failed', dashboardResult.error?.code ?? categoryResult.error?.code)
    return null
  }

  if(audit){
    const auditResult = await rpc.rpc('record_impact_analytics_event', {
      p_action: 'IMPACT_DASHBOARD_ACCESSED', p_year: filters.year, p_format: 'screen',
      p_metadata: { month: filters.month, category_filter: filters.categoryId ? 'selected' : null, status: filters.status },
    })
    if(auditResult.error) console.error('[impact-analytics] dashboard access audit failed')
  }

  return normalizeDashboard(dashboardResult.data, array(categoryResult.data).map((category) => ({ id: String(category.id), name: String(category.name) })))
}

export async function getImpactEventAnalytics(eventId: string): Promise<ImpactEventDetail | null> {
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const detailResult = await rpc.rpc('get_impact_event_detail', { p_event_id: eventId })
  if(detailResult.error || !detailResult.data) return null
  const detail = detailResult.data as ImpactEventDetail
  const year = Number(String(detail.event.date).slice(0, 4))
  const auditResult = await rpc.rpc('record_impact_analytics_event', {
    p_action: 'IMPACT_EVENT_DETAIL_VIEWED', p_year: year, p_format: 'screen', p_metadata: { event_id: eventId },
  })
  if(auditResult.error) console.error('[impact-analytics] detail access audit failed')
  return detail
}

export async function getAdvisorImpactSummary(year: number): Promise<ImpactAnalyticsData | null> {
  const filters: ImpactDashboardFilters = { year, month: null, categoryId: null, status: 'trusted' }
  const data = await getImpactAnalytics(filters, false)
  if(!data) return null
  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const auditResult = await rpc.rpc('record_impact_analytics_event', {
    p_action: 'IMPACT_ADVISOR_SUMMARY_VIEWED', p_year: year, p_format: 'screen', p_metadata: {},
  })
  if(auditResult.error) console.error('[impact-analytics] advisor summary audit failed')
  return data
}

function normalizeDashboard(value: unknown, categories: Array<{ id: string; name: string }>): ImpactAnalyticsData {
  const data = (value ?? {}) as Record<string, unknown>
  const filters = (data.filters ?? {}) as Record<string, unknown>
  const overview = (data.overview ?? {}) as Record<string, unknown>
  const contribution = (data.volunteerContribution ?? {}) as Record<string, unknown>
  return {
    filters: {
      year: number(filters.year), month: nullableNumber(filters.month), categoryId: nullableString(filters.categoryId),
      status: String(filters.status ?? 'trusted') as ImpactDashboardFilters['status'],
    },
    overview: {
      totalEvents: number(overview.total_events), totalVolunteers: number(overview.total_volunteers),
      totalVolunteerHours: number(overview.total_volunteer_hours), totalBeneficiaries: number(overview.total_beneficiaries),
      totalImpactRecords: number(overview.total_impact_records), publishedActivities: number(overview.published_activities),
    },
    monthlyTrend: array(data.monthlyTrend).map((row) => ({
      monthNumber: number(row.month_number), eventsConducted: number(row.events_conducted),
      volunteerParticipation: number(row.volunteer_participation), beneficiaryCount: number(row.beneficiary_count), volunteerHours: number(row.volunteer_hours),
    })),
    events: array(data.events).map((row) => ({
      eventId: String(row.eventId), eventName: String(row.eventName), eventDate: String(row.eventDate), location: String(row.location ?? ''), status: String(row.status),
      volunteers: number(row.volunteers), volunteerHours: number(row.volunteerHours), beneficiaries: number(row.beneficiaries), budgetUsed: number(row.budgetUsed),
      categories: array(row.categories).map((category) => ({ id: String(category.id), name: String(category.name) })),
    })),
    categorySummary: array(data.categorySummary).map((row) => ({ categoryId: String(row.categoryId), categoryName: String(row.categoryName), eventCount: number(row.eventCount), beneficiaryCount: number(row.beneficiaryCount), volunteerHours: number(row.volunteerHours) })),
    sdgSummary: array(data.sdgSummary).map((row) => ({ sdgId: String(row.sdgId), goalNumber: number(row.goalNumber), name: String(row.name), eventCount: number(row.eventCount), beneficiaryCount: number(row.beneficiaryCount), volunteerHours: number(row.volunteerHours) })),
    departmentContribution: array(data.departmentContribution).map((row) => ({ departmentId: String(row.departmentId), departmentName: String(row.departmentName), eventsSupported: number(row.eventsSupported), volunteerHours: number(row.volunteerHours), completedTasks: number(row.completedTasks) })),
    volunteerContribution: { activeVolunteers: number(contribution.activeVolunteers), calculatedVolunteerHours: number(contribution.calculatedVolunteerHours), averageHoursPerVolunteer: number(contribution.averageHoursPerVolunteer) },
    availableYears: (Array.isArray(data.availableYears) ? data.availableYears : []).map(number), categories,
  }
}

function array(value: unknown){ return Array.isArray(value) ? value as Array<Record<string, unknown>> : [] }
function number(value: unknown){ const parsed = Number(value); return Number.isFinite(parsed) ? parsed : 0 }
function nullableNumber(value: unknown){ return value === null || value === undefined ? null : number(value) }
function nullableString(value: unknown){ return typeof value === 'string' && value.length > 0 ? value : null }


