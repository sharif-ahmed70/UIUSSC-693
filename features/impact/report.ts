import type { ImpactAnalyticsData } from './analytics-types'

export function buildImpactReportLines(data: ImpactAnalyticsData){
  return [
    `Reporting year: ${data.filters.year}`,
    `Total activities: ${data.overview.totalEvents}`,
    `Volunteer engagements: ${data.overview.totalVolunteers}`,
    `Volunteer hours: ${data.overview.totalVolunteerHours}`,
    `Beneficiaries reached: ${data.overview.totalBeneficiaries}`,
    `Published activities: ${data.overview.publishedActivities}`,
    '', 'Event impact',
    ...data.events.map((event) => `${event.eventDate} | ${event.eventName} | ${event.volunteers} volunteers | ${event.volunteerHours} hours | ${event.beneficiaries} beneficiaries | ${event.status}`),
    '', 'Category summary',
    ...data.categorySummary.map((row) => `${row.categoryName}: ${row.eventCount} events, ${row.beneficiaryCount} beneficiaries, ${row.volunteerHours} hours`),
    '', 'SDG summary',
    ...data.sdgSummary.map((row) => `SDG ${row.goalNumber} - ${row.name}: ${row.eventCount} events, ${row.beneficiaryCount} beneficiaries`),
    '', 'Department contribution',
    ...data.departmentContribution.map((row) => `${row.departmentName}: ${row.eventsSupported} events, ${row.volunteerHours} hours, ${row.completedTasks} completed tasks`),
  ]
}

export function buildImpactExcel(data: ImpactAnalyticsData){
  const sections = [
    table('Impact Summary', ['Metric', 'Value'], [
      ['Year', data.filters.year], ['Total Activities', data.overview.totalEvents], ['Volunteer Engagements', data.overview.totalVolunteers],
      ['Volunteer Hours', data.overview.totalVolunteerHours], ['Beneficiaries Reached', data.overview.totalBeneficiaries], ['Published Activities', data.overview.publishedActivities],
    ]),
    table('Event List', ['Date', 'Event', 'Categories', 'Volunteers', 'Hours', 'Beneficiaries', 'Status'], data.events.map((event) => [event.eventDate, event.eventName, event.categories.map((category) => category.name).join(', '), event.volunteers, event.volunteerHours, event.beneficiaries, event.status])),
    table('Category Summary', ['Category', 'Events', 'Beneficiaries', 'Volunteer Hours'], data.categorySummary.map((row) => [row.categoryName, row.eventCount, row.beneficiaryCount, row.volunteerHours])),
    table('SDG Summary', ['SDG', 'Goal', 'Events', 'Beneficiaries', 'Volunteer Hours'], data.sdgSummary.map((row) => [row.goalNumber, row.name, row.eventCount, row.beneficiaryCount, row.volunteerHours])),
    table('Department Contribution', ['Department', 'Events Supported', 'Volunteer Hours', 'Tasks Completed'], data.departmentContribution.map((row) => [row.departmentName, row.eventsSupported, row.volunteerHours, row.completedTasks])),
  ]
  return `<!doctype html><html><head><meta charset="utf-8"><title>UIUSSC Impact Report</title></head><body>${sections.join('<br>')}</body></html>`
}

function table(title: string, headers: string[], rows: Array<Array<string | number>>){
  return `<h2>${escapeHtml(title)}</h2><table border="1"><thead><tr>${headers.map((header) => `<th>${escapeHtml(header)}</th>`).join('')}</tr></thead><tbody>${rows.map((row) => `<tr>${row.map((value) => `<td>${escapeHtml(String(value))}</td>`).join('')}</tr>`).join('')}</tbody></table>`
}

function escapeHtml(value: string){
  return value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;')
}

