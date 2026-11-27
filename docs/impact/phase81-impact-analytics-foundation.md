# Phase 8.1 Impact Analytics Data Foundation

## Purpose

Phase 8.1 adds a governed impact data layer above the existing UIUSSC operational systems. It does not replace events, attendance, event assignments, tasks, KPI evaluations, blood support, gallery content, notifications, or audit logs.

## Source-of-truth map

| Impact concern | Existing authoritative source |
| --- | --- |
| Event identity and public dates | `events` |
| Internal event lifecycle | `club_event_operations` |
| Department support | `event_department_assignments` |
| Volunteer duty roster and duty duration | `event_volunteer_assignments` |
| Meeting and booth attendance | `volunteer_department_attendance_events`, `volunteer_attendance_records`, `volunteer_booth_attendance_records` |
| Completed operational work | `event_department_tasks` and `event_task_assignees` |
| Volunteer identity | `volunteer_profiles` |
| Authorization | `has_effective_permission()` |
| Audit evidence | `club_audit_logs` through `write_club_audit_log()` |

## Added data

- `event_impact_records`: one governed outcome record per existing event.
- `impact_categories`: controlled social-impact classification.
- `event_impact_categories`: event-to-category mapping.
- `sdg_goals`: SDG reference data.
- `event_sdg_mappings`: event-to-SDG mapping.

No volunteer, event, attendance, assignment, task, or KPI facts are duplicated.

## Lifecycle

```text
Draft -> Submitted -> Verified -> Published
              |
              -> Rejected to Draft with a correction reason
```

- `impact.manage` can create, edit, and submit draft records.
- `impact.verify` can reject submitted records, verify them, and publish verified records.
- A creator cannot verify their own record.
- Verified and published records are immutable through the ordinary save function.
- All writes use controlled RPCs; authenticated users receive no direct table write privilege.

## Server-side aggregates

`get_event_volunteer_contribution()` reads canonical attendance, duty assignments, and completed event tasks. It returns department-level event contribution with distinct volunteers, attendance hours, assigned-duty hours, total calculated volunteer hours, and completed tasks.

`get_annual_impact_summary()` reports verified/published event totals for a year.

`get_department_impact_contribution()` reports department-supported events, calculated volunteer hours, and completed tasks.

Attendance hours are derived from booth attendance slots or the linked event start/end time. Missing source timestamps produce zero calculated hours instead of an invented duration.

## Admin foundation

`/admin/impact` provides:

- events missing impact records;
- draft impact entry and editing;
- submitted records awaiting verification;
- verify/reject actions;
- verified/published records;
- publish action.

Charts, public impact pages, annual PDF reports, and sponsor dashboards are intentionally deferred.

## Verification

The rollback-only acceptance test is:

```text
supabase/drafts/202607170020_phase81_impact_analytics_security_tests.sql
```

It verifies permission isolation, validation, self-verification prevention, lifecycle transitions, verified-record immutability, report execution, and audit creation using authenticated JWT contexts. Test fixtures are rolled back.

