-- Phase 6.2 manual security acceptance tests.
-- Execute each section as the described authenticated account.

-- 1. Assigned member before department acceptance.
-- Expected: checklist is visible according to department scope, but task
-- execution RPCs fail because assignee status is pending_acceptance.
select public.get_event_checklist('<event-id>'::uuid);
select public.update_own_event_task_progress('<task-id>'::uuid, 10, 'Must fail before acceptance');

-- 2. Ordinary department member attempts responsibility acceptance.
-- Expected: false / 42501 because event.checklist.accept is restricted to
-- Department Head and Deputy Head through own_department scope.
select public.can_accept_event_checklist_responsibility('<department-assignment-id>'::uuid);
select public.accept_event_checklist_responsibility('<department-assignment-id>'::uuid);

-- 3. Department Head accepts own department responsibility.
-- Expected: accepted_by/accepted_at are stored, pending assignees become active,
-- members receive notifications, and task execution succeeds.
select public.accept_event_checklist_responsibility('<department-assignment-id>'::uuid);
select public.update_own_event_task_progress('<task-id>'::uuid, 10, 'Execution started after acceptance');

-- 4. Department Head attempts another department's acceptance.
-- Expected: 42501.
select public.accept_event_checklist_responsibility('<other-department-assignment-id>'::uuid);

-- 5. Modification request.
-- Expected: reason is required, assignees remain pending, Core Panel receives
-- notifications, and only event.checklist.manage can reopen the responsibility.
select public.request_event_checklist_responsibility_modification(
  '<department-assignment-id>'::uuid,
  'Deadline and member allocation need revision.'
);
select public.reopen_event_checklist_responsibility(
  '<department-assignment-id>'::uuid,
  'Deadline and assignments updated.'
);

-- 6. Weight isolation.
-- Expected: checklist manager can change weight; Department Head/member cannot.
select public.set_event_checklist_task_weight('<checklist-task-id>'::uuid, 'critical', 10);
select public.set_event_checklist_template_item_weight('<template-item-id>'::uuid, 'high', 7);

-- 7. Reassignment before acceptance.
-- Expected: new assignee is pending_acceptance and receives position/department
-- snapshots. Revocation records actor, reason, and previous status.
select public.assign_event_task_member('<task-id>'::uuid, '<profile-id>'::uuid, 'primary');
select public.revoke_event_task_member('<task-assignee-id>'::uuid, 'Responsibility reassigned');

-- 8. Member performance privacy.
-- Expected: member can read own timeline; unauthorized users cannot read another
-- member. Department reviewers are limited to members with metrics in their scope.
select public.get_member_checklist_performance_timeline(
  '<own-profile-id>'::uuid,
  '2026-01-01'::date,
  '2026-12-31'::date
);
select public.get_member_checklist_performance_timeline(
  '<unrelated-profile-id>'::uuid,
  '2026-01-01'::date,
  '2026-12-31'::date
);

-- 9. Position review foundation.
-- Expected: returns separate attendance, raw task, contribution, and timeline
-- sections. It must not return or persist a final KPI score.
select public.get_member_position_review_foundation(
  '<profile-id>'::uuid,
  '2026-05-01'::date,
  '2026-08-31'::date,
  'Summer 2026'
);
