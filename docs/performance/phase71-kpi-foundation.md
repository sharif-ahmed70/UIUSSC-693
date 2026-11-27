# Phase 7.1 KPI Foundation

Phase 7.1 adds an internal, Core Panel-only KPI snapshot layer. It does not replace or write to attendance, task, responsibility, event, position, department, or profile source tables.

## Authorization

The permissions `performance.view`, `performance.review`, and `performance.manage` are resolved through `has_effective_permission()`. Policies are attached to active positions where `club_positions.is_core_panel = true`. KPI functions also require an approved profile with an active Core Panel position, so a platform role alone does not grant KPI access.

KPI tables expose authenticated `SELECT` only through RLS and `performance.view`. All writes use security-definer RPCs that recheck the relevant performance permission. Student, member, and non-Core Panel dashboards do not query or display KPI data.

## Score Model

- Attendance: attendance percentage multiplied by 40%, maximum 40 points.
- Task performance: 50% completion, 25% deadline, and 25% quality, then multiplied by 40%, maximum 40 points.
- Contribution: reviewer averages across leadership, teamwork, initiative, and problem solving, normalized from 1-5 to a maximum of 20 points.
- Final score: sum of the three weighted components, clamped to 0-100.

Responsibility acceptance, completion, missed responsibility, and completed event-duty counts are stored as raw contextual metrics. They do not silently alter the manually reviewed contribution score.

## Source Data

- Canonical attendance: `volunteer_department_attendance_events` and `volunteer_attendance_records`, with meeting membership and assignment-backed booth roster context.
- Task execution: synchronized `task_performance_metrics`, sourced from checklist tasks, assignees, submissions, revisions, and approvals.
- Responsibility context: `event_task_assignees` and `event_department_tasks`.
- Additional contribution context: completed `event_volunteer_assignments`.

Recalculation updates only the member-period KPI snapshot and writes `KPI_CALCULATED` to `club_audit_logs`. Contribution reviews and internal notes are separately attributable and audited.
