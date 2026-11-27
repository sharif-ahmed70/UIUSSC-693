-- Phase 6.2 assignee lifecycle hardening for pending department acceptance.

create unique index if not exists event_task_assignees_one_open_profile_idx
  on public.event_task_assignees (task_id, volunteer_profile_id)
  where assignment_status in ('pending_acceptance', 'active');

create or replace function public.assign_event_task_member(
  p_task_id uuid,
  p_volunteer_profile_id uuid,
  p_assignment_role text default 'contributor'
)
returns table(task_assignee_id uuid, assignment_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.cm5b_current_approved_profile();
  v_task public.event_department_tasks%rowtype;
  v_assignee public.event_task_assignees%rowtype;
  v_previous_status text;
  v_responsibility_status text;
  v_assignee_status text := 'active';
begin
  select * into v_task from public.event_department_tasks where id = p_task_id for update;
  if v_actor is null or not found then
    raise exception 'Task not found' using errcode = '02000';
  end if;
  if v_task.task_status in ('completed', 'cancelled') then
    raise exception 'Closed tasks cannot receive assignees' using errcode = '22023';
  end if;
  if not (
    public.cm5b_has_task_permission('tasks.assign', v_task.event_id, v_task.department_id)
    or public.cm5b_is_department_task_manager(v_task.department_id)
  ) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  perform public.cm5b_assert_active_department_member(p_volunteer_profile_id, v_task.department_id);

  select department_assignment.checklist_responsibility_status
  into v_responsibility_status
  from public.event_department_assignments department_assignment
  join public.event_task_assignments checklist_task
    on checklist_task.event_department_task_id = p_task_id
  where department_assignment.id = v_task.event_department_assignment_id
  limit 1;

  if v_responsibility_status is not null and v_responsibility_status <> 'accepted' then
    v_assignee_status := 'pending_acceptance';
  end if;

  insert into public.event_task_assignees (
    task_id, volunteer_profile_id, assignment_role, assignment_status,
    assigned_by, accepted_at
  )
  values (
    p_task_id, p_volunteer_profile_id, coalesce(p_assignment_role, 'contributor'),
    v_assignee_status, v_actor,
    case when v_assignee_status = 'active' then now() else null end
  )
  returning * into v_assignee;

  insert into public.event_task_assignee_history (
    task_assignee_id, task_id, volunteer_profile_id,
    previous_status, new_status, previous_role, new_role,
    actor_profile_id, reason, metadata
  )
  values (
    v_assignee.id, v_assignee.task_id, v_assignee.volunteer_profile_id,
    null, v_assignee.assignment_status, null, v_assignee.assignment_role,
    v_actor, 'Task member assigned',
    jsonb_build_object('checklist_responsibility_status', v_responsibility_status)
  );

  if v_task.task_status = 'draft' and v_assignee_status = 'active' then
    v_previous_status := v_task.task_status;
    update public.event_department_tasks
    set task_status = 'assigned', updated_by = v_actor
    where id = v_task.id
    returning * into v_task;

    insert into public.event_task_status_history (
      task_id, event_department_assignment_id, event_id, department_id,
      previous_status, new_status, previous_progress, new_progress,
      actor_profile_id, reason
    )
    values (
      v_task.id, v_task.event_department_assignment_id, v_task.event_id, v_task.department_id,
      v_previous_status, v_task.task_status, 0, v_task.progress_percent,
      v_actor, 'First active assignee added'
    );
  end if;

  perform public.write_club_audit_log(
    'tasks.assign_member',
    'event_task_assignee',
    v_assignee.id,
    v_task.department_id,
    jsonb_build_object(
      'task_id', v_task.id,
      'role', v_assignee.assignment_role,
      'assignment_status', v_assignee.assignment_status,
      'position_name', v_assignee.position_name_snapshot,
      'department_role', v_assignee.department_role_snapshot
    )
  );
  return query select v_assignee.id, v_assignee.assignment_status;
end;
$$;

create or replace function public.revoke_event_task_member(p_task_assignee_id uuid, p_reason text)
returns table(task_assignee_id uuid, assignment_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.cm5b_current_approved_profile();
  v_assignee public.event_task_assignees%rowtype;
  v_task public.event_department_tasks%rowtype;
  v_previous_status text;
begin
  select * into v_assignee from public.event_task_assignees where id = p_task_assignee_id for update;
  if v_actor is null or not found then
    raise exception 'Assignee not found' using errcode = '02000';
  end if;
  select * into v_task from public.event_department_tasks where id = v_assignee.task_id for update;

  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'Revocation reason is required' using errcode = '22023';
  end if;
  if not (
    public.cm5b_has_task_permission('tasks.assign', v_task.event_id, v_task.department_id)
    or public.cm5b_is_department_task_manager(v_task.department_id)
  ) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if v_assignee.assignment_status not in ('active', 'pending_acceptance') then
    return query select v_assignee.id, v_assignee.assignment_status;
    return;
  end if;

  v_previous_status := v_assignee.assignment_status;
  update public.event_task_assignees
  set assignment_status = 'revoked',
      revoked_by = v_actor,
      revoked_at = now(),
      revocation_reason = btrim(p_reason)
  where id = v_assignee.id
  returning * into v_assignee;

  insert into public.event_task_assignee_history (
    task_assignee_id, task_id, volunteer_profile_id,
    previous_status, new_status, previous_role, new_role,
    actor_profile_id, reason, metadata
  )
  values (
    v_assignee.id, v_assignee.task_id, v_assignee.volunteer_profile_id,
    v_previous_status, 'revoked', v_assignee.assignment_role, v_assignee.assignment_role,
    v_actor, p_reason,
    jsonb_build_object(
      'position_name', v_assignee.position_name_snapshot,
      'department_role', v_assignee.department_role_snapshot
    )
  );

  perform public.write_club_audit_log(
    'tasks.revoke_member',
    'event_task_assignee',
    v_assignee.id,
    v_task.department_id,
    jsonb_build_object(
      'task_id', v_task.id,
      'previous_status', v_previous_status,
      'reason', btrim(p_reason)
    )
  );
  return query select v_assignee.id, v_assignee.assignment_status;
end;
$$;

create or replace function public.sync_task_performance_from_assignee()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_task public.event_department_tasks%rowtype;
begin
  select * into v_task from public.event_department_tasks where id = new.task_id;

  if new.assignment_status in ('pending_acceptance', 'active', 'completed') then
    insert into public.task_performance_metrics (
      task_id, event_id, department_id, volunteer_profile_id, assigned_at,
      responsibility_accepted_at, started_at, completed_at, deadline,
      delay_seconds, was_late, approval_status, importance_level,
      performance_weight, position_name_snapshot, position_slug_snapshot,
      department_role_snapshot
    )
    values (
      new.task_id, v_task.event_id, v_task.department_id, new.volunteer_profile_id,
      coalesce(new.assigned_at, now()), new.accepted_at, v_task.started_at,
      coalesce(new.completed_at, v_task.completed_at), v_task.due_at,
      case when v_task.due_at is null or v_task.completed_at is null then 0 else greatest(extract(epoch from (v_task.completed_at - v_task.due_at))::bigint, 0) end,
      v_task.due_at is not null and coalesce(v_task.completed_at, now()) > v_task.due_at,
      case when v_task.task_status = 'completed' then 'approved' else 'pending' end,
      v_task.importance_level, v_task.performance_weight,
      new.position_name_snapshot, new.position_slug_snapshot,
      new.department_role_snapshot
    )
    on conflict (task_id, volunteer_profile_id) do update set
      responsibility_accepted_at = coalesce(task_performance_metrics.responsibility_accepted_at, excluded.responsibility_accepted_at),
      completed_at = coalesce(task_performance_metrics.completed_at, excluded.completed_at),
      deadline = excluded.deadline,
      importance_level = excluded.importance_level,
      performance_weight = excluded.performance_weight,
      position_name_snapshot = coalesce(task_performance_metrics.position_name_snapshot, excluded.position_name_snapshot),
      position_slug_snapshot = coalesce(task_performance_metrics.position_slug_snapshot, excluded.position_slug_snapshot),
      department_role_snapshot = coalesce(task_performance_metrics.department_role_snapshot, excluded.department_role_snapshot),
      updated_at = now();
  elsif new.assignment_status = 'revoked' then
    update public.task_performance_metrics
    set approval_status = 'cancelled'
    where task_id = new.task_id
      and volunteer_profile_id = new.volunteer_profile_id;
  end if;
  return new;
end;
$$;
