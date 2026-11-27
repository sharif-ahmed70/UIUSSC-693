import { NextRequest } from 'next/server'
import { impactDashboardFiltersSchema } from '@/features/impact/analytics-schemas'
import { getImpactAnalytics } from '@/features/impact/analytics-queries'
import { buildImpactExcel, buildImpactReportLines } from '@/features/impact/report'
import { createSimplePdf } from '@/lib/reports/simplePdf'
import { createServerSupabaseClient } from '@/lib/supabase/server'

export const dynamic = 'force-dynamic'
type RpcClient = { rpc: (name: string, args: Record<string, unknown>) => PromiseLike<{ error: { message?: string } | null }> }

export async function GET(request: NextRequest){
  const params = request.nextUrl.searchParams
  const parsed = impactDashboardFiltersSchema.safeParse({ year: params.get('year') ?? new Date().getFullYear(), month: params.get('month') ?? undefined, categoryId: params.get('categoryId') ?? undefined, status: params.get('status') ?? 'trusted' })
  if(!parsed.success) return new Response('Invalid report filters', { status: 400 })
  const format = params.get('format') === 'excel' ? 'excel' : 'pdf'
  const data = await getImpactAnalytics(parsed.data, false)
  if(!data) return new Response('Not found', { status: 404 })

  const supabase = await createServerSupabaseClient()
  const rpc = supabase as unknown as RpcClient
  const metadata = { report_type: 'annual_impact_summary', month: parsed.data.month, category_filter: parsed.data.categoryId ? 'selected' : null, status: parsed.data.status, event_count: data.events.length }
  const [reportAudit, exportAudit] = await Promise.all([
    rpc.rpc('record_impact_analytics_event', { p_action: 'IMPACT_REPORT_GENERATED', p_year: parsed.data.year, p_format: format, p_metadata: metadata }),
    rpc.rpc('record_impact_analytics_event', { p_action: 'IMPACT_EXPORT_CREATED', p_year: parsed.data.year, p_format: format, p_metadata: metadata }),
  ])
  if(reportAudit.error || exportAudit.error) return new Response('Report audit logging failed', { status: 500 })

  const filename = `uiussc-impact-summary-${parsed.data.year}`
  if(format === 'excel') return new Response(buildImpactExcel(data), { headers: { 'Content-Type': 'application/vnd.ms-excel; charset=utf-8', 'Content-Disposition': `attachment; filename="${filename}.xls"`, 'Cache-Control': 'private, no-store', 'X-Robots-Tag': 'noindex, nofollow, noarchive' } })
  const pdf = createSimplePdf('UIUSSC Impact Analytics Summary', buildImpactReportLines(data))
  return new Response(new Uint8Array(pdf), { headers: { 'Content-Type': 'application/pdf', 'Content-Disposition': `attachment; filename="${filename}.pdf"`, 'Cache-Control': 'private, no-store', 'X-Robots-Tag': 'noindex, nofollow, noarchive' } })
}


