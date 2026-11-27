-- Phase 6.2 verification queries.

select permission_key, module_key, risk_level, supports_department_scope
from public.system_permissions
where permission_key in (
  'event.checklist.manage',
  'event.checklist.accept',
  'event.checklist.review'
)
order by permission_key;

select
  template.title,
  item.serial_number,
  item.task_title,
  item.importance_level,
  item.performance_weight,
  department.name as department_name
from public.event_checklist_items item
join public.event_checklist_templates template on template.id = item.template_id
join public.club_departments department on department.id = item.department_id
order by template.title, item.serial_number;

select
  event.title as event_title,
  department.name as department_name,
  assignment.checklist_responsibility_status,
  accepter.full_name as accepted_by,
  assignment.accepted_at,
  requester.full_name as modification_requested_by,
  assignment.modification_requested_at,
  assignment.modification_request_reason
from public.event_department_assignments assignment
join public.events event on event.id = assignment.event_id
join public.club_departments department on department.id = assignment.department_id
left join public.volunteer_profiles accepter on accepter.id = assignment.accepted_by
left join public.volunteer_profiles requester on requester.id = assignment.modification_requested_by
where assignment.checklist_responsibility_status <> 'not_required'
order by event.event_date desc, department.name;

select
  event.title as event_title,
  department.name as department_name,
  task.title as task_title,
  assignee.assignment_status,
  profile.full_name as assigned_member,
  assignee.position_name_snapshot,
  assignee.department_role_snapshot,
  assignee.assigned_at,
  assignee.accepted_at,
  assignee.completed_at,
  assignee.approved_at,
  task.importance_level,
  task.performance_weight
from public.event_task_assignees assignee
join public.event_department_tasks task on task.id = assignee.task_id
join public.events event on event.id = task.event_id
join public.club_departments department on department.id = task.department_id
join public.volunteer_profiles profile on profile.id = assignee.volunteer_profile_id
order by event.event_date desc, task.title, profile.full_name;

select
  profile.full_name,
  event.title as event_title,
  department.name as department_name,
  metric.position_name_snapshot,
  metric.department_role_snapshot,
  metric.importance_level,
  metric.performance_weight,
  metric.assigned_at,
  metric.responsibility_accepted_at,
  metric.first_submitted_at,
  metric.completed_at,
  metric.was_late,
  metric.delay_seconds,
  metric.rejected_count,
  metric.revision_count,
  metric.approval_status
from public.task_performance_metrics metric
join public.volunteer_profiles profile on profile.id = metric.volunteer_profile_id
join public.events event on event.id = metric.event_id
join public.club_departments department on department.id = metric.department_id
order by metric.updated_at desc;

select
  history.event_department_assignment_id,
  event.title as event_title,
  department.name as department_name,
  history.previous_status,
  history.new_status,
  profile.full_name as changed_by,
  history.reason,
  history.changed_at
from public.event_department_responsibility_history history
join public.events event on event.id = history.event_id
join public.club_departments department on department.id = history.department_id
left join public.volunteer_profiles profile on profile.id = history.changed_by
order by history.changed_at desc;

-- Replace placeholders when verifying a specific event/member.
select public.get_event_checklist_responsibilities('<event-id>'::uuid);
select public.get_member_checklist_performance_timeline(
  '<profile-id>'::uuid,
  '2026-01-01'::date,
  '2026-12-31'::date
);
select public.get_member_position_review_foundation(
  '<profile-id>'::uuid,
  '2026-01-01'::date,
  '2026-12-31'::date,
  '2026 Review'
);

select action, entity_type, entity_id, department_id, metadata, created_at
from public.club_audit_logs
where action in (
  'event.checklist.responsibility_accept',
  'event.checklist.responsibility_modification_request',
  'event.checklist.responsibility_reopen',
  'event.checklist.template_task_weight',
  'event.checklist.task_weight',
  'tasks.assign_member',
  'tasks.revoke_member',
  'tasks.review_submission'
)
order by created_at desc;
