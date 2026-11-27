-- Phase 6.1 manual security acceptance tests.
-- Replace placeholders and execute each section as the described authenticated user.

-- 1. Member outside an assigned department.
-- Expected: no unrelated checklist tasks, updates, metrics, or progress rows.
select public.get_event_checklist('<event-id>'::uuid);
select public.get_event_checklist_progress('<event-id>'::uuid);
select * from public.event_task_updates where task_id = '<other-department-task-id>'::uuid;

-- 2. Approved assigned member.
-- Expected: can start and update assigned tasks only. An unrelated task returns 42501.
select public.add_event_task_update(
  '<assigned-task-id>'::uuid,
  'Campaign content prepared and scheduled.',
  50,
  '[{"evidenceType":"document","label":"Content plan","url":"https://example.com/content-plan"}]'::jsonb
);
select public.add_event_task_update(
  '<other-department-task-id>'::uuid,
  'Unauthorized update attempt.',
  50,
  '[]'::jsonb
);

-- 3. Department Head with event.checklist.review / own_department.
-- Expected: can begin review for own department, cannot review another department.
select public.begin_event_task_review('<own-department-submission-id>'::uuid);
select public.begin_event_task_review('<other-department-submission-id>'::uuid);

-- 4. Active Core Panel member.
-- Expected: template CRUD and full checklist progress are available through
-- event.checklist.manage/review resolved by has_effective_permission().
select public.list_event_checklist_templates();
select public.get_event_checklist_progress('<event-id>'::uuid);

-- 5. Ordinary assigned member attempting template mutation.
-- Expected: 42501.
select public.create_event_checklist_template(
  'unauthorized_template',
  'Unauthorized Template',
  'This must not be created.'
);

-- 6. Archived template.
-- Expected: archive succeeds for manager; loading it into a new checklist
-- fails with "Archived checklist templates cannot be loaded".
select public.archive_event_checklist_template('<template-id>'::uuid);
select public.load_event_checklist_template('<event-without-checklist-id>'::uuid, '<archived-event-type>');

-- 7. Submitted → Under Review → Approved/Revision Required.
-- Expected: begin review generates submission/checklist history. Revision
-- requires a reason through review_event_task_submission.
select public.begin_event_task_review('<submitted-submission-id>'::uuid);
select public.review_event_task_submission('<submitted-submission-id>'::uuid, 'request_revision', 'University logo must be corrected.');

-- 8. Raw performance isolation.
-- Expected: member sees own metrics only; checklist managers/reviewers see
-- event-scoped rows according to the RLS policy.
select public.get_my_event_task_performance();
select * from public.task_performance_metrics order by updated_at desc;

-- 9. Delay tracking.
-- Set a test task deadline in the past, then run the refresh.
-- Expected: checklist task is_delayed=true, delay_seconds > 0, raw metrics
-- was_late=true, and assigned members/department heads receive notifications.
select public.refresh_event_checklist_delays();
