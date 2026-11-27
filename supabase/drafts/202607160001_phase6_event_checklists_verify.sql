-- Phase 6 verification queries.
-- Run after applying 202607160001_phase6_event_checklists.sql.

select permission_key, module_key, risk_level
from public.system_permissions
where permission_key in (
  'event.checklist.manage',
  'event.checklist.update',
  'event.checklist.review'
)
order by permission_key;

select
  template.event_type,
  template.title,
  count(item.id) as template_task_count,
  count(distinct item.department_id) as department_count
from public.event_checklist_templates template
left join public.event_checklist_items item on item.template_id = template.id
where template.event_type = 'blood_donation'
group by template.id;

select
  item.serial_number,
  item.task_title,
  department.name as department_name,
  item.priority,
  item.default_deadline_days
from public.event_checklist_items item
join public.event_checklist_templates template on template.id = item.template_id
join public.club_departments department on department.id = item.department_id
where template.event_type = 'blood_donation'
order by item.serial_number;

select
  instance.event_id,
  event.title,
  instance.checklist_status,
  count(assignment.id) as checklist_tasks,
  count(assignment.event_department_task_id) as linked_existing_tasks,
  count(assignment.id) filter (where assignment.status = 'approved') as approved_tasks
from public.event_checklist_instances instance
join public.events event on event.id = instance.event_id
left join public.event_task_assignments assignment on assignment.checklist_instance_id = instance.id
group by instance.id, event.id
order by instance.created_at desc;

select
  assignment.id,
  event.title as event_title,
  department.name as department_name,
  assignment.task_title,
  assignment.status,
  assignment.completed_by_profile_id,
  assignment.completed_at,
  assignment.delay_seconds,
  assignment.approved_by_profile_id,
  assignment.approved_at,
  submission.submission_status
from public.event_task_assignments assignment
join public.events event on event.id = assignment.event_id
join public.club_departments department on department.id = assignment.department_id
left join public.event_task_submissions submission
  on submission.task_id = assignment.event_department_task_id
 and submission.submission_status in ('submitted', 'under_review', 'revision_requested', 'approved')
order by event.event_date desc, assignment.serial_number;

select
  notification.recipient_profile_id,
  notification.title,
  notification.message,
  notification.category,
  notification.related_module,
  notification.related_record_id,
  notification.action_url,
  notification.created_at
from public.notifications notification
where notification.related_module = 'event_checklist'
order by notification.created_at desc;

select
  audit.action,
  audit.entity_type,
  audit.entity_id,
  audit.department_id,
  audit.metadata,
  audit.created_at
from public.club_audit_logs audit
where audit.action like 'event.checklist.%'
order by audit.created_at desc;
