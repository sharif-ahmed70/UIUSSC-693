# Phase 7.3 KPI Governance and Review Cycles

## Purpose

Phase 7.3 converts the confidential Core Panel KPI feature into an auditable governance workflow. It does not change the Phase 7.1 scoring formula or any attendance, task, responsibility, authentication, or permission model.

## Evaluation Lifecycle

Evaluation periods now follow:

`draft -> active -> under_review -> finalized -> archived`

- Draft: period configuration can be edited.
- Active: contribution reviews and KPI calculation are permitted.
- Under review: meetings, notes, recommendations, and improvement plans are recorded.
- Finalized: KPI evaluations, contribution reviews, notes, and recommendations are database-frozen.
- Archived: read-only historical access remains available.

Lifecycle transitions require `performance.manage`, a reason, and an audit record.

## Governance Records

- `performance_review_meetings`: meeting date, attendees, discussion summary, and decision.
- `performance_reviews`: extended with a meeting reference and immutable supporting KPI snapshot.
- `improvement_plans`: extended with dates, target score, success criteria, and failed status.
- `performance_recognitions`: positive contribution and excellence records.
- `kpi_correction_requests`: audited requests for frozen evaluations; requests do not silently overwrite KPI data.
- `kpi_re_evaluation_links`: explicit before/after evaluation comparison records.

## Confidentiality

All tables use RLS and all RPCs use `can_access_performance()`. That helper requires both active Core Panel membership and the effective `performance.*` capability resolved by `has_effective_permission()`.

There are no hardcoded title checks, member-visible KPI routes, rankings, leaderboards, or automatic position changes.

## UI

`/admin/performance` now includes:

- Evaluation lifecycle controls
- Action Required metrics
- Existing KPI and department analytics
- Aggregate annual advisor summary
- Audited advisor PDF and Excel exports

`/admin/performance/member/[id]` now includes:

- Active-period contribution review
- Under-review meeting records
- Meeting-linked position recommendations
- Enhanced improvement plans
- Recognition records
- Finalized-evaluation correction requests
- Meeting, recognition, correction, and re-evaluation history

## Verification

- Migrations deployed through `202607170019` on the linked development project.
- Rollback test verified lifecycle transitions, active-only calculation, meeting-linked recommendation evidence, finalization freeze, improvement plans, recognition, correction requests, advisor summaries, and audit events.
- UIU Student and Volunteer Head publishable-key accounts were denied governance and advisor RPCs with SQLSTATE `42501`.
- Rollback test left zero persistent test periods.
- Next.js production build passed.
