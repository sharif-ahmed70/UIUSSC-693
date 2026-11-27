-- Phase 6 manual security acceptance tests.
-- Execute each block while authenticated as the described test account.

-- A. Ordinary approved member without a checklist department membership:
-- Expected: list_event_checklists returns no unrelated checklist and
-- get_event_checklist raises 42501 for an unrelated event.
select public.list_event_checklists();
select public.get_event_checklist('<unrelated-event-id>'::uuid);

-- B. Approved Marketing Department member:
-- Expected: the checklist is visible, but its tasks array contains only
-- rows whose departmentId is the Marketing Department id.
select public.get_event_checklist('<blood-donation-event-id>'::uuid);

-- C. Approved member of another assigned department:
-- Expected: the same event overview is visible and the tasks array contains
-- only that member's approved department tasks.
select public.get_event_checklist('<blood-donation-event-id>'::uuid);

-- D. Active Core Panel member:
-- Expected: the full master checklist is visible. canManage/canReview reflect
-- effective permissions; panel visibility alone does not grant mutation.
select public.get_event_checklist('<blood-donation-event-id>'::uuid);

-- E. Account with event.checklist.manage:
-- Expected: load/add/update/remove/publish RPCs succeed and are audited.
select public.load_event_checklist_template('<draft-event-id>'::uuid, 'blood_donation');
select public.publish_event_checklist('<draft-event-id>'::uuid);

-- F. Department member attempting structural mutation:
-- Expected: 42501 because event.checklist.update permits operational task
-- updates only; checklist structure remains manage-only.
select public.remove_event_checklist_task('<checklist-assignment-id>'::uuid);

-- G. Department isolation on existing tasks:
-- Expected: event_department_tasks RLS exposes only tasks permitted by the
-- existing CM-5 task policies. Opening another department's /staff/tasks/:id
-- returns not found.
select id, department_id, title, task_status
from public.event_department_tasks
where event_id = '<blood-donation-event-id>'::uuid;

-- H. Notification verification:
-- Expected after publish: approved members of every assigned department have
-- a TASK notification with related_module = event_checklist.
-- Expected after submit: active Core Panel members receive a review notice.
select title, message, category, related_module, action_url
from public.notifications
where related_module = 'event_checklist'
order by created_at desc;
