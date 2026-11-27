# Phase 7.2 KPI Dashboard and Performance Reviews

## Scope

Phase 7.2 extends the Phase 7.1 Core Panel KPI foundation with confidential analytics, member review profiles, position recommendations, improvement plans, and audited report exports.

The Phase 7.1 calculation engine remains unchanged:

- Attendance: 40 points
- Task performance: 40 points
- Contribution review: 20 points

No attendance, task, responsibility, authentication, registration, or permission source model was changed.

## Access Boundary

Every read and write uses `can_access_performance()`, which requires:

1. An approved, active volunteer profile.
2. An active position marked as Core Panel.
3. The corresponding effective permission resolved by `has_effective_permission()`.

The UI does not hardcode position names. Department Heads, Volunteer Heads, normal Panel Members, General Members, and UIU Students remain excluded unless the authoritative position-policy model explicitly makes them active Core Panel members with the relevant effective permission.

## Database Additions

- `performance_reviews`: append-oriented position recommendations with reviewer attribution.
- `improvement_plans`: development actions, assigned reviewer, follow-up date, and status lifecycle.
- `get_performance_dashboard()`: period and department summary analytics.
- `get_member_kpi_review()`: member KPI breakdown, review history, timeline, and trends.
- `get_performance_reviewers()`: server-authoritative active Core Panel reviewer selector.
- Audited review, recommendation, plan, status, and report RPCs.

Direct writes remain revoked. RLS permits confidential reads only through the Core Panel performance boundary.

## Routes

- `/admin/performance`: evaluation-period dashboard, summary cards, department analytics, filters, and member list.
- `/admin/performance/member/[id]`: KPI breakdown, timeline, trend, contribution review, review notes, position review, and improvement plans.
- `/admin/performance/reports/member/[id]`: audited PDF or Excel-compatible report download.

## Audit Actions

- `PERFORMANCE_REVIEW_CREATED`
- `PERFORMANCE_RECOMMENDATION_UPDATED`
- `IMPROVEMENT_PLAN_CREATED`
- `IMPROVEMENT_PLAN_STATUS_UPDATED`
- `KPI_REVIEW_COMMENT_ADDED` (existing Phase 7.1 action)
- `PERFORMANCE_REPORT_GENERATED`

## Verification

- Linked development migrations applied through `202607170012`.
- Rollback acceptance test passed for unauthorized denial, Core Panel capabilities, review/plan lifecycle, report audit, and audit completeness.
- Publishable-key checks denied UIU Student and Volunteer Head accounts with SQLSTATE `42501`.
- Rollback test left zero persistent evaluation periods.
- PDF byte generator passed envelope validation.
- Next.js production build passed with dashboard, member review, and report routes.
