-- Phase 6.1 verification queries. Run after migrations 202607160002 and 003.

select
  template.id,
  template.event_type,
  template.title,
  template.template_status,
  template.source_template_id,
  count(item.id) as task_count
from public.event_checklist_templates template
left join public.event_checklist_items item on item.template_id = template.id
group by template.id
order by template.template_status, template.title;

select
  assignment.task_title,
  department.name as department,
  assignment.status,
  assignment.is_delayed,
  assignment.due_at,
  assignment.delay_seconds,
  assignment.completed_at,
  assignment.approved_at
from public.event_task_assignments assignment
join public.club_departments department on department.id = assignment.department_id
order by assignment.updated_at desc;

select
  history.event_task_assignment_id,
  history.previous_status,
  history.new_status,
  profile.full_name as changed_by,
  history.changed_at,
  history.source_record_type,
  history.source_record_id
from public.event_checklist_task_status_history history
left join public.volunteer_profiles profile on profile.id = history.changed_by
order by history.changed_at desc;

select
  task.title,
  profile.full_name as member,
  task_update.update_note,
  task_update.progress_percent,
  count(evidence.id) as evidence_count,
  task_update.created_at
from public.event_task_updates task_update
join public.event_department_tasks task on task.id = task_update.task_id
join public.volunteer_profiles profile on profile.id = task_update.created_by
left join public.event_task_update_evidence_links evidence on evidence.task_update_id = task_update.id
group by task.id, profile.id, task_update.id
order by task_update.created_at desc;

select
  task.title,
  profile.full_name as member,
  metric.assigned_at,
  metric.started_at,
  metric.first_submitted_at,
  metric.completed_at,
  metric.deadline,
  metric.was_late,
  metric.delay_seconds,
  metric.revision_count,
  metric.approval_status,
  metric.reviewed_at
from public.task_performance_metrics metric
join public.event_department_tasks task on task.id = metric.task_id
join public.volunteer_profiles profile on profile.id = metric.volunteer_profile_id
order by metric.updated_at desc;

select public.refresh_event_checklist_delays() as delayed_tasks_refreshed;

select
  title,
  message,
  recipient_profile_id,
  related_module,
  related_record_id,
  created_at
from public.notifications
where related_module = 'event_checklist'
order by created_at desc;

select action, entity_type, entity_id, department_id, metadata, created_at
from public.club_audit_logs
where action like 'event.checklist.%'
   or action in ('tasks.add_update', 'tasks.begin_review')
order by created_at desc;
