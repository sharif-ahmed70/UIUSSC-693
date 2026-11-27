# Phase 8.2 Core Panel Impact Analytics Dashboard

## Scope

Phase 8.2 adds internal reporting surfaces above the Phase 8.1 impact foundation. It does not add or copy event, attendance, task, assignment, KPI, volunteer, donor, notification, or checklist data.

## Routes

| Route | Purpose |
| --- | --- |
| `/admin/impact/dashboard` | Filtered impact analytics dashboard |
| `/admin/impact/events/[id]` | Governed event impact detail |
| `/admin/impact/advisor-summary` | Advisor-friendly annual summary |
| `/admin/impact/export` | Audited PDF or Excel export |

All routes require `impact.view` through the existing effective-permission resolver and admin layout. Impact management and verification continue to use `impact.manage` and `impact.verify` respectively.

## Server-side read models

`get_impact_dashboard(year, month, category, status)` returns:

- overview totals;
- monthly trend;
- event performance rows;
- impact category summary;
- SDG summary;
- department contribution;
- distinct operational-volunteer contribution;
- available reporting years.

`get_impact_event_detail(event_id)` returns one event outcome with its category, SDG, and department contribution summaries.

The read models reference only Phase 8.1 impact records and existing operational tables. No KPI evaluation or review table is queried.

## Reporting semantics

The default `trusted` filter includes verified and published records. Draft and submitted records remain available to authorized Core Panel users through explicit status filters.

- Overview volunteer totals use verified event impact records.
- Monthly participation uses event-level volunteer counts.
- Department hours use canonical attendance and assignment duration aggregation.
- Active volunteers are distinct profiles found in attendance, event duty, or task-assignment sources.
- Missing operational timestamps remain zero rather than being estimated.

## Export privacy

PDF and Excel exports include only:

- impact overview;
- event list;
- category summary;
- SDG summary;
- department contribution.

Exports exclude names of volunteers, student IDs, email addresses, phone numbers, KPI scores, performance reviews, rankings, donor identities, and blood-operation details.

## Audit actions

- `IMPACT_DASHBOARD_ACCESSED`
- `IMPACT_ADVISOR_SUMMARY_VIEWED`
- `IMPACT_EVENT_DETAIL_VIEWED`
- `IMPACT_REPORT_GENERATED`
- `IMPACT_EXPORT_CREATED`

All actions use the existing `write_club_audit_log()` helper.

## Verification

The rollback-only authenticated test is:

```text
supabase/drafts/202607170021_phase82_impact_dashboard_security_tests.sql
```

It verifies permission isolation, filtered aggregation accuracy, event details, privacy boundaries, and audit creation against the linked development project. All fixtures roll back.

