-- Backfill responsibility state for checklists published before Phase 6.2.
-- Started/submitted/completed work remains active; untouched work awaits acceptance.

with checklist_departments as (
  select
    department_assignment.id as assignment_id,
    department_assignment.event_id,
    department_assignment.department_id,
    department_assignment.assigned_by,
    max(instance.published_at) as published_at,
    bool_or(
      task.started_at is not null
      or task.progress_percent > 0
      or task.task_status in ('in_progress', 'blocked', 'ready_for_review', 'completed')
      or exists (
        select 1
        from public.event_task_submissions submission
        where submission.task_id = task.id
      )
    ) as has_activity
  from public.event_department_assignments department_assignment
  join public.event_department_tasks task
    on task.event_department_assignment_id = department_assignment.id
  join public.event_task_assignments checklist_task
    on checklist_task.event_department_task_id = task.id
  join public.event_checklist_instances instance
    on instance.id = checklist_task.checklist_instance_id
  where instance.checklist_status in ('published', 'completed', 'archived')
  group by department_assignment.id
)
update public.event_department_assignments assignment
set checklist_responsibility_status = case when source.has_activity then 'accepted' else 'pending' end,
    accepted_by = case when source.has_activity then coalesce(assignment.accepted_by, source.assigned_by) else null end,
    accepted_at = case when source.has_activity then coalesce(assignment.accepted_at, source.published_at, assignment.assigned_at) else null end
from checklist_departments source
where assignment.id = source.assignment_id
  and assignment.checklist_responsibility_status = 'not_required';

update public.event_task_assignees assignee
set assignment_status = 'pending_acceptance',
    accepted_at = null
from public.event_department_tasks task
join public.event_department_assignments assignment
  on assignment.id = task.event_department_assignment_id
join public.event_task_assignments checklist_task
  on checklist_task.event_department_task_id = task.id
where assignee.task_id = task.id
  and assignment.checklist_responsibility_status = 'pending'
  and assignee.assignment_status = 'active';

update public.event_task_assignees assignee
set accepted_at = coalesce(assignee.accepted_at, assignment.accepted_at)
from public.event_department_tasks task
join public.event_department_assignments assignment
  on assignment.id = task.event_department_assignment_id
join public.event_task_assignments checklist_task
  on checklist_task.event_department_task_id = task.id
where assignee.task_id = task.id
  and assignment.checklist_responsibility_status = 'accepted'
  and assignee.assignment_status in ('active', 'completed');

update public.task_performance_metrics metric
set responsibility_accepted_at = assignment.accepted_at,
    importance_level = task.importance_level,
    performance_weight = task.performance_weight,
    position_name_snapshot = coalesce(metric.position_name_snapshot, assignee.position_name_snapshot),
    position_slug_snapshot = coalesce(metric.position_slug_snapshot, assignee.position_slug_snapshot),
    department_role_snapshot = coalesce(metric.department_role_snapshot, assignee.department_role_snapshot)
from public.event_department_tasks task
join public.event_department_assignments assignment
  on assignment.id = task.event_department_assignment_id
join public.event_task_assignments checklist_task
  on checklist_task.event_department_task_id = task.id
join public.event_task_assignees assignee
  on assignee.task_id = task.id
where metric.task_id = task.id
  and metric.volunteer_profile_id = assignee.volunteer_profile_id
  and assignment.checklist_responsibility_status = 'accepted';

insert into public.event_department_responsibility_history (
  event_department_assignment_id, event_id, department_id,
  previous_status, new_status, changed_by, reason, metadata
)
select
  assignment.id,
  assignment.event_id,
  assignment.department_id,
  'not_required',
  assignment.checklist_responsibility_status,
  assignment.accepted_by,
  case
    when assignment.checklist_responsibility_status = 'accepted'
      then 'Phase 6.2 backfill preserved existing checklist execution'
    else 'Phase 6.2 backfill requires department acceptance before execution'
  end,
  jsonb_build_object('phase', '6.2', 'backfill', true)
from public.event_department_assignments assignment
where assignment.checklist_responsibility_status in ('pending', 'accepted')
  and exists (
    select 1
    from public.event_department_tasks task
    join public.event_task_assignments checklist_task
      on checklist_task.event_department_task_id = task.id
    where task.event_department_assignment_id = assignment.id
  )
  and not exists (
    select 1
    from public.event_department_responsibility_history history
    where history.event_department_assignment_id = assignment.id
  );
