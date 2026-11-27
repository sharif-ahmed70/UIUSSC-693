-- Phase 6.2: department responsibility acceptance, weighted tasks,
-- member responsibility snapshots, and read-only KPI foundations.

insert into public.system_permissions (
  permission_key, module_key, name, description, risk_level,
  supports_global_scope, supports_department_scope, supports_event_scope, supports_record_scope
)
values (
  'event.checklist.accept',
  'events',
  'Accept checklist responsibility',
  'Accept or request modification of checklist responsibilities for an assigned department.',
  'elevated',
  false,
  true,
  true,
  true
)
on conflict (permission_key) do update set
  name = excluded.name,
  description = excluded.description,
  risk_level = excluded.risk_level,
  supports_global_scope = excluded.supports_global_scope,
  supports_department_scope = excluded.supports_department_scope,
  supports_event_scope = excluded.supports_event_scope,
  supports_record_scope = excluded.supports_record_scope,
  updated_at = now();

insert into public.department_role_permission_policies (
  department_role, permission_id, effect, scope_rule, requires_approval, approval_policy_key
)
select role_name, permission.id, 'allow', 'own_department', false, null
from public.system_permissions permission
cross join (values ('department_head'), ('deputy_head')) roles(role_name)
where permission.permission_key = 'event.checklist.accept'
on conflict (department_role, permission_id, scope_rule) where is_active = true
do update set
  effect = excluded.effect,
  requires_approval = false,
  approval_policy_key = null,
  is_active = true,
  updated_at = now();

alter table public.event_checklist_items
  add column if not exists importance_level text not null default 'medium',
  add column if not exists performance_weight integer not null default 5;

alter table public.event_checklist_items
  drop constraint if exists event_checklist_items_importance_check;
alter table public.event_checklist_items
  add constraint event_checklist_items_importance_check
  check (importance_level in ('low', 'medium', 'high', 'critical'));
alter table public.event_checklist_items
  drop constraint if exists event_checklist_items_weight_check;
alter table public.event_checklist_items
  add constraint event_checklist_items_weight_check
  check (performance_weight between 1 and 10);

alter table public.event_task_assignments
  add column if not exists importance_level text not null default 'medium',
  add column if not exists performance_weight integer not null default 5;

alter table public.event_task_assignments
  drop constraint if exists event_task_assignments_importance_check;
alter table public.event_task_assignments
  add constraint event_task_assignments_importance_check
  check (importance_level in ('low', 'medium', 'high', 'critical'));
alter table public.event_task_assignments
  drop constraint if exists event_task_assignments_weight_check;
alter table public.event_task_assignments
  add constraint event_task_assignments_weight_check
  check (performance_weight between 1 and 10);

alter table public.event_department_tasks
  add column if not exists importance_level text not null default 'medium',
  add column if not exists performance_weight integer not null default 5;

alter table public.event_department_tasks
  drop constraint if exists event_department_tasks_importance_check;
alter table public.event_department_tasks
  add constraint event_department_tasks_importance_check
  check (importance_level in ('low', 'medium', 'high', 'critical'));
alter table public.event_department_tasks
  drop constraint if exists event_department_tasks_weight_check;
alter table public.event_department_tasks
  add constraint event_department_tasks_weight_check
  check (performance_weight between 1 and 10);

update public.event_checklist_items
set importance_level = case priority
      when 'low' then 'low'
      when 'high' then 'high'
      when 'urgent' then 'critical'
      else 'medium'
    end,
    performance_weight = case priority
      when 'low' then 2
      when 'high' then 7
      when 'urgent' then 10
      else 5
    end;

update public.event_task_assignments
set importance_level = case priority
      when 'low' then 'low'
      when 'high' then 'high'
      when 'urgent' then 'critical'
      else 'medium'
    end,
    performance_weight = case priority
      when 'low' then 2
      when 'high' then 7
      when 'urgent' then 10
      else 5
    end;

update public.event_department_tasks task
set importance_level = coalesce(checklist.importance_level, case task.priority when 'low' then 'low' when 'high' then 'high' when 'urgent' then 'critical' else 'medium' end),
    performance_weight = coalesce(checklist.performance_weight, case task.priority when 'low' then 2 when 'high' then 7 when 'urgent' then 10 else 5 end)
from public.event_task_assignments checklist
where checklist.event_department_task_id = task.id;

alter table public.event_department_assignments
  add column if not exists checklist_responsibility_status text not null default 'not_required',
  add column if not exists modification_requested_by uuid references public.volunteer_profiles(id) on delete set null,
  add column if not exists modification_requested_at timestamptz,
  add column if not exists modification_request_reason text,
  add column if not exists responsibility_reopened_by uuid references public.volunteer_profiles(id) on delete set null,
  add column if not exists responsibility_reopened_at timestamptz,
  add column if not exists responsibility_reopen_note text;

alter table public.event_department_assignments
  drop constraint if exists event_department_assignments_checklist_responsibility_check;
alter table public.event_department_assignments
  add constraint event_department_assignments_checklist_responsibility_check
  check (checklist_responsibility_status in ('not_required', 'pending', 'accepted', 'modification_requested'));
alter table public.event_department_assignments
  drop constraint if exists event_department_assignments_modification_reason_check;
alter table public.event_department_assignments
  add constraint event_department_assignments_modification_reason_check
  check (
    checklist_responsibility_status <> 'modification_requested'
    or nullif(btrim(coalesce(modification_request_reason, '')), '') is not null
  );

alter table public.event_task_assignees
  add column if not exists department_id uuid references public.club_departments(id) on delete set null,
  add column if not exists position_assignment_id uuid references public.volunteer_club_positions(id) on delete set null,
  add column if not exists position_name_snapshot text,
  add column if not exists position_slug_snapshot text,
  add column if not exists department_role_snapshot text,
  add column if not exists accepted_at timestamptz,
  add column if not exists completed_at timestamptz,
  add column if not exists approved_at timestamptz;

alter table public.event_task_assignees
  drop constraint if exists event_task_assignees_status_check;
alter table public.event_task_assignees
  add constraint event_task_assignees_status_check
  check (assignment_status in ('pending_acceptance', 'active', 'revoked', 'completed'));

alter table public.task_performance_metrics
  add column if not exists responsibility_accepted_at timestamptz,
  add column if not exists importance_level text not null default 'medium',
  add column if not exists performance_weight integer not null default 5,
  add column if not exists position_name_snapshot text,
  add column if not exists position_slug_snapshot text,
  add column if not exists department_role_snapshot text,
  add column if not exists rejected_count integer not null default 0;

alter table public.task_performance_metrics
  drop constraint if exists task_performance_metrics_importance_check;
alter table public.task_performance_metrics
  add constraint task_performance_metrics_importance_check
  check (importance_level in ('low', 'medium', 'high', 'critical'));
alter table public.task_performance_metrics
  drop constraint if exists task_performance_metrics_weight_check;
alter table public.task_performance_metrics
  add constraint task_performance_metrics_weight_check
  check (performance_weight between 1 and 10);
alter table public.task_performance_metrics
  drop constraint if exists task_performance_metrics_rejected_check;
alter table public.task_performance_metrics
  add constraint task_performance_metrics_rejected_check
  check (rejected_count >= 0);

create table if not exists public.event_department_responsibility_history (
  id uuid primary key default gen_random_uuid(),
  event_department_assignment_id uuid not null references public.event_department_assignments(id) on delete cascade,
  event_id uuid not null references public.events(id) on delete restrict,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  previous_status text,
  new_status text not null,
  changed_by uuid references public.volunteer_profiles(id) on delete set null,
  reason text,
  changed_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb,
  constraint event_department_responsibility_history_status_check
    check (new_status in ('pending', 'accepted', 'modification_requested'))
);

create index if not exists event_department_responsibility_history_assignment_idx
  on public.event_department_responsibility_history (event_department_assignment_id, changed_at desc);
create index if not exists event_task_assignees_department_idx
  on public.event_task_assignees (department_id, assignment_status);
create index if not exists task_performance_metrics_position_idx
  on public.task_performance_metrics (position_slug_snapshot, volunteer_profile_id);

create or replace function public.sync_checklist_importance_defaults()
returns trigger
language plpgsql
set search_path = public, auth, pg_temp
as $$
begin
  if tg_op = 'INSERT' or (tg_op = 'UPDATE' and old.priority is distinct from new.priority and old.importance_level = new.importance_level) then
    new.importance_level := case new.priority
      when 'low' then 'low'
      when 'high' then 'high'
      when 'urgent' then 'critical'
      else 'medium'
    end;
    new.performance_weight := case new.priority
      when 'low' then 2
      when 'high' then 7
      when 'urgent' then 10
      else 5
    end;
  end if;
  return new;
end;
$$;

drop trigger if exists sync_checklist_item_importance_defaults on public.event_checklist_items;
create trigger sync_checklist_item_importance_defaults
before insert or update of priority on public.event_checklist_items
for each row execute function public.sync_checklist_importance_defaults();

drop trigger if exists sync_checklist_assignment_importance_defaults on public.event_task_assignments;
create trigger sync_checklist_assignment_importance_defaults
before insert or update of priority on public.event_task_assignments
for each row execute function public.sync_checklist_importance_defaults();

create or replace function public.capture_event_task_assignee_responsibility()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_task public.event_department_tasks%rowtype;
  v_position record;
  v_department_role text;
begin
  select * into v_task from public.event_department_tasks where id = new.task_id;
  new.department_id := v_task.department_id;

  select assignment.id, position.name, position.slug
  into v_position
  from public.volunteer_club_positions assignment
  join public.club_positions position on position.id = assignment.club_position_id
  where assignment.volunteer_profile_id = new.volunteer_profile_id
    and assignment.status = 'active'
    and position.status = 'active'
  order by assignment.is_primary desc, assignment.assigned_at desc
  limit 1;

  select membership.department_role
  into v_department_role
  from public.volunteer_department_memberships membership
  where membership.volunteer_profile_id = new.volunteer_profile_id
    and membership.department_id = v_task.department_id
    and membership.membership_status = 'approved'
  order by membership.is_primary desc, membership.approved_at desc nulls last
  limit 1;

  new.position_assignment_id := coalesce(new.position_assignment_id, v_position.id);
  new.position_name_snapshot := coalesce(new.position_name_snapshot, v_position.name);
  new.position_slug_snapshot := coalesce(new.position_slug_snapshot, v_position.slug);
  new.department_role_snapshot := coalesce(new.department_role_snapshot, v_department_role);
  return new;
end;
$$;

drop trigger if exists capture_event_task_assignee_responsibility_trigger on public.event_task_assignees;
create trigger capture_event_task_assignee_responsibility_trigger
before insert or update of volunteer_profile_id, task_id on public.event_task_assignees
for each row execute function public.capture_event_task_assignee_responsibility();

update public.event_task_assignees assignee
set department_id = (select task.department_id from public.event_department_tasks task where task.id = assignee.task_id),
    position_assignment_id = (
      select position_assignment.id
      from public.volunteer_club_positions position_assignment
      join public.club_positions position on position.id = position_assignment.club_position_id
      where position_assignment.volunteer_profile_id = assignee.volunteer_profile_id
        and position_assignment.status = 'active'
        and position.status = 'active'
      order by position_assignment.is_primary desc, position_assignment.assigned_at desc
      limit 1
    ),
    position_name_snapshot = (
      select position.name
      from public.volunteer_club_positions position_assignment
      join public.club_positions position on position.id = position_assignment.club_position_id
      where position_assignment.volunteer_profile_id = assignee.volunteer_profile_id
        and position_assignment.status = 'active'
        and position.status = 'active'
      order by position_assignment.is_primary desc, position_assignment.assigned_at desc
      limit 1
    ),
    position_slug_snapshot = (
      select position.slug
      from public.volunteer_club_positions position_assignment
      join public.club_positions position on position.id = position_assignment.club_position_id
      where position_assignment.volunteer_profile_id = assignee.volunteer_profile_id
        and position_assignment.status = 'active'
        and position.status = 'active'
      order by position_assignment.is_primary desc, position_assignment.assigned_at desc
      limit 1
    ),
    department_role_snapshot = (
      select membership.department_role
      from public.volunteer_department_memberships membership
      join public.event_department_tasks task on task.department_id = membership.department_id
      where task.id = assignee.task_id
        and membership.volunteer_profile_id = assignee.volunteer_profile_id
        and membership.membership_status = 'approved'
      order by membership.is_primary desc, membership.approved_at desc nulls last
      limit 1
    );
create or replace function public.prepare_published_checklist_responsibility()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_task public.event_department_tasks%rowtype;
begin
  if old.event_department_task_id is null and new.event_department_task_id is not null then
    update public.event_department_tasks
    set importance_level = new.importance_level,
        performance_weight = new.performance_weight
    where id = new.event_department_task_id
    returning * into v_task;

    update public.event_department_assignments
    set checklist_responsibility_status = 'pending',
        accepted_by = null,
        accepted_at = null
    where id = v_task.event_department_assignment_id
      and checklist_responsibility_status = 'not_required';

    update public.event_task_assignees
    set assignment_status = 'pending_acceptance',
        accepted_at = null
    where task_id = new.event_department_task_id
      and assignment_status = 'active';

    update public.task_performance_metrics
    set importance_level = new.importance_level,
        performance_weight = new.performance_weight,
        position_name_snapshot = assignee.position_name_snapshot,
        position_slug_snapshot = assignee.position_slug_snapshot,
        department_role_snapshot = assignee.department_role_snapshot
    from public.event_task_assignees assignee
    where task_performance_metrics.task_id = new.event_department_task_id
      and assignee.task_id = task_performance_metrics.task_id
      and assignee.volunteer_profile_id = task_performance_metrics.volunteer_profile_id;
  end if;
  return new;
end;
$$;

drop trigger if exists prepare_published_checklist_responsibility_trigger on public.event_task_assignments;
create trigger prepare_published_checklist_responsibility_trigger
after update of event_department_task_id on public.event_task_assignments
for each row execute function public.prepare_published_checklist_responsibility();

create or replace function public.notify_checklist_responsibility_heads()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_assignment record;
  v_head record;
  v_event_title text;
begin
  if old.checklist_status = new.checklist_status or new.checklist_status <> 'published' then
    return new;
  end if;

  select title into v_event_title from public.events where id = new.event_id;
  for v_assignment in
    select distinct department_assignment.id, department_assignment.department_id
    from public.event_department_assignments department_assignment
    join public.event_department_tasks task on task.event_department_assignment_id = department_assignment.id
    join public.event_task_assignments checklist_task on checklist_task.event_department_task_id = task.id
    where checklist_task.checklist_instance_id = new.id
      and department_assignment.checklist_responsibility_status = 'pending'
  loop
    insert into public.event_department_responsibility_history (
      event_department_assignment_id, event_id, department_id,
      previous_status, new_status, changed_by, reason
    )
    values (
      v_assignment.id, new.event_id, v_assignment.department_id,
      'not_required', 'pending', new.published_by, 'Checklist published for department acceptance'
    )
    on conflict do nothing;

    for v_head in
      select membership.volunteer_profile_id
      from public.volunteer_department_memberships membership
      where membership.department_id = v_assignment.department_id
        and membership.membership_status = 'approved'
        and membership.department_role in ('department_head', 'deputy_head')
    loop
      perform public.send_notification(
        v_head.volunteer_profile_id,
        'Responsibility acceptance required',
        format('Review and accept your department responsibilities for %s', v_event_title),
        'TASK', 'HIGH', 'event_checklist_responsibility', v_assignment.id,
        format('/staff/checklists/%s', new.event_id)
      );
    end loop;
  end loop;
  return new;
end;
$$;

drop trigger if exists notify_checklist_responsibility_heads_trigger on public.event_checklist_instances;
create trigger notify_checklist_responsibility_heads_trigger
after update of checklist_status on public.event_checklist_instances
for each row execute function public.notify_checklist_responsibility_heads();

create or replace function public.can_accept_event_checklist_responsibility(p_assignment_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_assignment public.event_department_assignments%rowtype;
begin
  select * into v_assignment from public.event_department_assignments where id = p_assignment_id;
  if not found then return false; end if;
  return public.has_effective_permission('event.checklist.accept', 'department', v_assignment.department_id)
    and exists (
      select 1
      from public.volunteer_department_memberships membership
      where membership.volunteer_profile_id = public.current_volunteer_profile_id()
        and membership.department_id = v_assignment.department_id
        and membership.membership_status = 'approved'
    );
end;
$$;

create or replace function public.accept_event_checklist_responsibility(p_assignment_id uuid)
returns table(event_department_assignment_id uuid, responsibility_status text, activated_member_count integer)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.event_department_assignments%rowtype;
  v_previous text;
  v_count integer;
  v_member record;
  v_event_title text;
begin
  select * into v_assignment from public.event_department_assignments where id = p_assignment_id for update;
  if v_actor is null or not found or not public.can_accept_event_checklist_responsibility(p_assignment_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if v_assignment.checklist_responsibility_status not in ('pending', 'modification_requested') then
    raise exception 'Responsibility is not awaiting acceptance' using errcode = '22023';
  end if;

  v_previous := v_assignment.checklist_responsibility_status;
  update public.event_department_assignments
  set checklist_responsibility_status = 'accepted',
      assignment_status = case when assignment_status = 'assigned' then 'acknowledged' else assignment_status end,
      accepted_by = v_actor,
      accepted_at = now()
  where id = p_assignment_id
  returning * into v_assignment;

  update public.event_task_assignees assignee
  set assignment_status = 'active',
      accepted_at = coalesce(accepted_at, now())
  from public.event_department_tasks task
  where task.id = assignee.task_id
    and task.event_department_assignment_id = p_assignment_id
    and assignee.assignment_status = 'pending_acceptance';
  get diagnostics v_count = row_count;

  update public.task_performance_metrics metric
  set responsibility_accepted_at = coalesce(responsibility_accepted_at, v_assignment.accepted_at),
      importance_level = task.importance_level,
      performance_weight = task.performance_weight,
      position_name_snapshot = assignee.position_name_snapshot,
      position_slug_snapshot = assignee.position_slug_snapshot,
      department_role_snapshot = assignee.department_role_snapshot
  from public.event_department_tasks task
  join public.event_task_assignees assignee on assignee.task_id = task.id
  where task.event_department_assignment_id = p_assignment_id
    and metric.task_id = task.id
    and metric.volunteer_profile_id = assignee.volunteer_profile_id;

  insert into public.event_department_responsibility_history (
    event_department_assignment_id, event_id, department_id,
    previous_status, new_status, changed_by, reason
  )
  values (
    p_assignment_id, v_assignment.event_id, v_assignment.department_id,
    v_previous, 'accepted', v_actor, 'Department responsibility accepted'
  );

  select title into v_event_title from public.events where id = v_assignment.event_id;
  for v_member in
    select distinct assignee.volunteer_profile_id
    from public.event_task_assignees assignee
    join public.event_department_tasks task on task.id = assignee.task_id
    where task.event_department_assignment_id = p_assignment_id
      and assignee.assignment_status = 'active'
  loop
    perform public.send_notification(
      v_member.volunteer_profile_id,
      'Department responsibility accepted',
      format('Your department tasks for %s are now active', v_event_title),
      'TASK', 'NORMAL', 'event_checklist_responsibility', p_assignment_id,
      format('/staff/checklists/%s', v_assignment.event_id)
    );
  end loop;

  perform public.write_club_audit_log(
    'event.checklist.responsibility_accept',
    'event_department_assignment',
    p_assignment_id,
    v_assignment.department_id,
    jsonb_build_object('event_id', v_assignment.event_id, 'activated_member_count', v_count)
  );
  return query select p_assignment_id, 'accepted'::text, v_count;
end;
$$;

create or replace function public.request_event_checklist_responsibility_modification(
  p_assignment_id uuid,
  p_reason text
)
returns table(event_department_assignment_id uuid, responsibility_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.event_department_assignments%rowtype;
  v_previous text;
  v_reviewer record;
  v_event_title text;
  v_department_name text;
begin
  select * into v_assignment from public.event_department_assignments where id = p_assignment_id for update;
  if v_actor is null or not found or not public.can_accept_event_checklist_responsibility(p_assignment_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if v_assignment.checklist_responsibility_status <> 'pending' then
    raise exception 'Responsibility is not awaiting a response' using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'Modification reason is required' using errcode = '22023';
  end if;

  v_previous := v_assignment.checklist_responsibility_status;
  update public.event_department_assignments
  set checklist_responsibility_status = 'modification_requested',
      modification_requested_by = v_actor,
      modification_requested_at = now(),
      modification_request_reason = btrim(p_reason)
  where id = p_assignment_id
  returning * into v_assignment;

  insert into public.event_department_responsibility_history (
    event_department_assignment_id, event_id, department_id,
    previous_status, new_status, changed_by, reason
  )
  values (
    p_assignment_id, v_assignment.event_id, v_assignment.department_id,
    v_previous, 'modification_requested', v_actor, btrim(p_reason)
  );

  select event.title, department.name
  into v_event_title, v_department_name
  from public.events event
  join public.club_departments department on department.id = v_assignment.department_id
  where event.id = v_assignment.event_id;

  for v_reviewer in
    select distinct position_assignment.volunteer_profile_id
    from public.volunteer_club_positions position_assignment
    join public.club_positions position on position.id = position_assignment.club_position_id
    where position_assignment.status = 'active'
      and position.status = 'active'
      and position.is_core_panel = true
  loop
    perform public.send_notification(
      v_reviewer.volunteer_profile_id,
      'Checklist modification requested',
      format('%s requested changes to responsibilities for %s', v_department_name, v_event_title),
      'TASK', 'HIGH', 'event_checklist_responsibility', p_assignment_id,
      format('/admin/events/%s', (select id from public.club_event_operations where event_id = v_assignment.event_id))
    );
  end loop;

  perform public.write_club_audit_log(
    'event.checklist.responsibility_modification_request',
    'event_department_assignment',
    p_assignment_id,
    v_assignment.department_id,
    jsonb_build_object('event_id', v_assignment.event_id, 'reason', btrim(p_reason))
  );
  return query select p_assignment_id, 'modification_requested'::text;
end;
$$;

create or replace function public.reopen_event_checklist_responsibility(
  p_assignment_id uuid,
  p_note text default null
)
returns table(event_department_assignment_id uuid, responsibility_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.event_department_assignments%rowtype;
  v_head record;
  v_previous text;
  v_event_title text;
begin
  select * into v_assignment from public.event_department_assignments where id = p_assignment_id for update;
  if v_actor is null or not found or not (
    public.has_effective_permission('event.checklist.manage', 'global', null)
    or public.has_effective_permission('event.checklist.manage', 'event', v_assignment.event_id)
  ) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if v_assignment.checklist_responsibility_status <> 'modification_requested' then
    raise exception 'No modification request is pending' using errcode = '22023';
  end if;

  v_previous := v_assignment.checklist_responsibility_status;
  update public.event_department_assignments
  set checklist_responsibility_status = 'pending',
      responsibility_reopened_by = v_actor,
      responsibility_reopened_at = now(),
      responsibility_reopen_note = nullif(btrim(coalesce(p_note, '')), '')
  where id = p_assignment_id
  returning * into v_assignment;

  insert into public.event_department_responsibility_history (
    event_department_assignment_id, event_id, department_id,
    previous_status, new_status, changed_by, reason
  )
  values (
    p_assignment_id, v_assignment.event_id, v_assignment.department_id,
    v_previous, 'pending', v_actor, nullif(btrim(coalesce(p_note, '')), '')
  );

  select title into v_event_title from public.events where id = v_assignment.event_id;
  for v_head in
    select membership.volunteer_profile_id
    from public.volunteer_department_memberships membership
    where membership.department_id = v_assignment.department_id
      and membership.membership_status = 'approved'
      and membership.department_role in ('department_head', 'deputy_head')
  loop
    perform public.send_notification(
      v_head.volunteer_profile_id,
      'Checklist ready for acceptance',
      format('Updated responsibilities for %s are ready for review', v_event_title),
      'TASK', 'HIGH', 'event_checklist_responsibility', p_assignment_id,
      format('/staff/checklists/%s', v_assignment.event_id)
    );
  end loop;

  perform public.write_club_audit_log(
    'event.checklist.responsibility_reopen',
    'event_department_assignment',
    p_assignment_id,
    v_assignment.department_id,
    jsonb_build_object('event_id', v_assignment.event_id, 'note', nullif(btrim(coalesce(p_note, '')), ''))
  );
  return query select p_assignment_id, 'pending'::text;
end;
$$;

create or replace function public.set_event_checklist_template_item_weight(
  p_item_id uuid,
  p_importance_level text,
  p_performance_weight integer
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_item public.event_checklist_items%rowtype;
  v_priority text;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_importance_level not in ('low', 'medium', 'high', 'critical')
     or p_performance_weight < 1 or p_performance_weight > 10 then
    raise exception 'Invalid task weight' using errcode = '22023';
  end if;

  v_priority := case p_importance_level when 'low' then 'low' when 'high' then 'high' when 'critical' then 'urgent' else 'normal' end;
  update public.event_checklist_items
  set importance_level = p_importance_level,
      performance_weight = p_performance_weight,
      priority = v_priority
  where id = p_item_id
  returning * into v_item;
  if not found then raise exception 'Template task not found' using errcode = '02000'; end if;

  perform public.write_club_audit_log(
    'event.checklist.template_task_weight',
    'event_checklist_item',
    p_item_id,
    v_item.department_id,
    jsonb_build_object('template_id', v_item.template_id, 'importance_level', p_importance_level, 'performance_weight', p_performance_weight)
  );
  return p_item_id;
end;
$$;

create or replace function public.set_event_checklist_task_weight(
  p_assignment_id uuid,
  p_importance_level text,
  p_performance_weight integer
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_assignment public.event_task_assignments%rowtype;
  v_priority text;
begin
  select * into v_assignment from public.event_task_assignments where id = p_assignment_id for update;
  if not found or not public.can_manage_event_checklist(v_assignment.event_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_importance_level not in ('low', 'medium', 'high', 'critical')
     or p_performance_weight < 1 or p_performance_weight > 10 then
    raise exception 'Invalid task weight' using errcode = '22023';
  end if;

  v_priority := case p_importance_level when 'low' then 'low' when 'high' then 'high' when 'critical' then 'urgent' else 'normal' end;
  update public.event_task_assignments
  set importance_level = p_importance_level,
      performance_weight = p_performance_weight,
      priority = v_priority
  where id = p_assignment_id
  returning * into v_assignment;

  if v_assignment.event_department_task_id is not null then
    update public.event_department_tasks
    set importance_level = p_importance_level,
        performance_weight = p_performance_weight,
        priority = v_priority
    where id = v_assignment.event_department_task_id;

    update public.task_performance_metrics
    set importance_level = p_importance_level,
        performance_weight = p_performance_weight
    where task_id = v_assignment.event_department_task_id;
  end if;

  perform public.write_club_audit_log(
    'event.checklist.task_weight',
    'event_task_assignment',
    p_assignment_id,
    v_assignment.department_id,
    jsonb_build_object('event_id', v_assignment.event_id, 'importance_level', p_importance_level, 'performance_weight', p_performance_weight)
  );
  return p_assignment_id;
end;
$$;

create or replace function public.sync_member_responsibility_completion()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if new.assignment_status = 'active' and old.assignment_status = 'pending_acceptance' then
    new.accepted_at := coalesce(new.accepted_at, now());
  elsif new.assignment_status = 'completed' and old.assignment_status is distinct from 'completed' then
    new.completed_at := coalesce(new.completed_at, now());
  end if;
  return new;
end;
$$;

drop trigger if exists sync_member_responsibility_completion_trigger on public.event_task_assignees;
create trigger sync_member_responsibility_completion_trigger
before update of assignment_status on public.event_task_assignees
for each row execute function public.sync_member_responsibility_completion();

create or replace function public.sync_member_responsibility_approval()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if new.submission_status = 'approved' and old.submission_status is distinct from 'approved' then
    update public.event_task_assignees
    set approved_at = coalesce(approved_at, new.reviewed_at, now()),
        completed_at = coalesce(completed_at, new.submitted_at)
    where task_id = new.task_id;
  end if;
  return new;
end;
$$;

drop trigger if exists sync_member_responsibility_approval_trigger on public.event_task_submissions;
create trigger sync_member_responsibility_approval_trigger
after update of submission_status on public.event_task_submissions
for each row execute function public.sync_member_responsibility_approval();

create or replace function public.get_event_checklist_responsibilities(p_event_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_result jsonb;
begin
  if not (
    public.can_manage_event_checklist(p_event_id)
    or public.can_review_event_checklist(p_event_id)
    or public.is_event_checklist_panel_viewer()
    or exists (
      select 1
      from public.event_department_assignments assignment
      where assignment.event_id = p_event_id
        and assignment.checklist_responsibility_status <> 'not_required'
        and public.is_event_checklist_department_member(assignment.department_id)
    )
  ) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'assignmentId', summary.assignment_id,
    'departmentId', summary.department_id,
    'departmentName', summary.department_name,
    'status', summary.responsibility_status,
    'acceptedByName', summary.accepted_by_name,
    'acceptedAt', summary.accepted_at,
    'modificationReason', summary.modification_reason,
    'canAccept', public.can_accept_event_checklist_responsibility(summary.assignment_id),
    'canManage', public.can_manage_event_checklist(p_event_id),
    'totalTasks', summary.total_tasks,
    'approvedTasks', summary.approved_tasks,
    'pendingTasks', summary.pending_tasks,
    'delayedTasks', summary.delayed_tasks,
    'revisionRequiredTasks', summary.revision_tasks,
    'totalWeight', summary.total_weight,
    'approvedWeight', summary.approved_weight,
    'completionPercent', summary.completion_percent,
    'weightedCompletionPercent', summary.weighted_completion_percent
  ) order by summary.department_name), '[]'::jsonb)
  into v_result
  from (
    select
      assignment.id as assignment_id,
      assignment.department_id,
      department.name as department_name,
      assignment.checklist_responsibility_status as responsibility_status,
      accepter.full_name as accepted_by_name,
      assignment.accepted_at,
      assignment.modification_request_reason as modification_reason,
      count(checklist_task.id) as total_tasks,
      count(checklist_task.id) filter (where checklist_task.status = 'approved') as approved_tasks,
      count(checklist_task.id) filter (where checklist_task.status in ('pending', 'assigned', 'in_progress', 'submitted', 'under_review')) as pending_tasks,
      count(checklist_task.id) filter (where checklist_task.is_delayed) as delayed_tasks,
      count(checklist_task.id) filter (where checklist_task.status = 'revision_required') as revision_tasks,
      coalesce(sum(checklist_task.performance_weight), 0) as total_weight,
      coalesce(sum(checklist_task.performance_weight) filter (where checklist_task.status = 'approved'), 0) as approved_weight,
      case when count(checklist_task.id) = 0 then 0 else round(100.0 * count(checklist_task.id) filter (where checklist_task.status = 'approved') / count(checklist_task.id), 2) end as completion_percent,
      case when coalesce(sum(checklist_task.performance_weight), 0) = 0 then 0
        else round(100.0 * coalesce(sum(checklist_task.performance_weight) filter (where checklist_task.status = 'approved'), 0) / sum(checklist_task.performance_weight), 2)
      end as weighted_completion_percent
    from public.event_department_assignments assignment
    join public.club_departments department on department.id = assignment.department_id
    left join public.volunteer_profiles accepter on accepter.id = assignment.accepted_by
    left join public.event_department_tasks task on task.event_department_assignment_id = assignment.id
    left join public.event_task_assignments checklist_task on checklist_task.event_department_task_id = task.id
    where assignment.event_id = p_event_id
      and assignment.checklist_responsibility_status <> 'not_required'
      and (
        public.can_manage_event_checklist(p_event_id)
        or public.can_review_event_checklist(p_event_id)
        or public.is_event_checklist_panel_viewer()
        or public.is_event_checklist_department_member(assignment.department_id)
      )
    group by assignment.id, department.id, accepter.id
  ) summary;
  return v_result;
end;
$$;

create or replace function public.get_event_checklist_template(p_template_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_template public.event_checklist_templates%rowtype;
  v_items jsonb;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into v_template from public.event_checklist_templates where id = p_template_id;
  if not found then return null; end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', item.id,
    'serialNumber', item.serial_number,
    'taskTitle', item.task_title,
    'taskDescription', item.task_description,
    'departmentId', item.department_id,
    'departmentName', department.name,
    'priority', item.priority,
    'importanceLevel', item.importance_level,
    'performanceWeight', item.performance_weight,
    'defaultDeadlineDays', item.default_deadline_days,
    'isRequired', item.is_required
  ) order by item.serial_number), '[]'::jsonb)
  into v_items
  from public.event_checklist_items item
  join public.club_departments department on department.id = item.department_id
  where item.template_id = p_template_id;

  return jsonb_build_object(
    'id', v_template.id,
    'eventType', v_template.event_type,
    'title', v_template.title,
    'description', v_template.description,
    'status', v_template.template_status,
    'sourceTemplateId', v_template.source_template_id,
    'items', v_items
  );
end;
$$;

create or replace function public.get_event_checklist(p_event_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_instance public.event_checklist_instances%rowtype;
  v_event public.events%rowtype;
  v_can_manage boolean;
  v_can_review boolean;
  v_panel boolean;
  v_tasks jsonb;
  v_count integer;
  v_approved integer;
begin
  select * into v_instance from public.event_checklist_instances where event_id = p_event_id;
  if not found then return null; end if;
  select * into v_event from public.events where id = p_event_id;
  v_can_manage := public.can_manage_event_checklist(p_event_id);
  v_can_review := public.can_review_event_checklist(p_event_id);
  v_panel := public.is_event_checklist_panel_viewer();

  if not (v_can_manage or v_can_review or v_panel or exists (
    select 1 from public.event_task_assignments item
    where item.checklist_instance_id = v_instance.id
      and public.is_event_checklist_department_member(item.department_id)
  )) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select
    coalesce(jsonb_agg(jsonb_build_object(
      'id', item.id,
      'serialNumber', item.serial_number,
      'taskTitle', item.task_title,
      'taskDescription', item.task_description,
      'departmentId', item.department_id,
      'departmentName', department.name,
      'priority', item.priority,
      'importanceLevel', item.importance_level,
      'performanceWeight', item.performance_weight,
      'dueAt', item.due_at,
      'isRequired', item.is_required,
      'status', item.status,
      'isDelayed', item.is_delayed,
      'assignedToProfileId', item.assigned_to_profile_id,
      'assignedToName', assignee.full_name,
      'eventTaskId', item.event_department_task_id,
      'completedAt', item.completed_at,
      'approvedAt', item.approved_at,
      'delaySeconds', item.delay_seconds,
      'responsibilityStatus', department_assignment.checklist_responsibility_status,
      'canUpdate', v_can_manage or (department_assignment.checklist_responsibility_status = 'accepted' and public.is_event_checklist_department_member(item.department_id))
    ) order by item.serial_number), '[]'::jsonb),
    count(item.id),
    count(item.id) filter (where item.status = 'approved')
  into v_tasks, v_count, v_approved
  from public.event_task_assignments item
  join public.club_departments department on department.id = item.department_id
  left join public.volunteer_profiles assignee on assignee.id = item.assigned_to_profile_id
  left join public.event_department_tasks task on task.id = item.event_department_task_id
  left join public.event_department_assignments department_assignment on department_assignment.id = task.event_department_assignment_id
  where item.checklist_instance_id = v_instance.id
    and (v_can_manage or v_can_review or v_panel or public.is_event_checklist_department_member(item.department_id));

  return jsonb_build_object(
    'instanceId', v_instance.id,
    'eventId', p_event_id,
    'eventTitle', v_event.title,
    'eventDate', v_event.event_date,
    'location', v_event.location,
    'checklistStatus', v_instance.checklist_status,
    'publishedAt', v_instance.published_at,
    'canManage', v_can_manage,
    'canReview', v_can_review,
    'isPanelViewer', v_panel,
    'taskCount', v_count,
    'approvedCount', v_approved,
    'progressPercent', case when v_count = 0 then 0 else round(100.0 * v_approved / v_count) end,
    'tasks', v_tasks
  );
end;
$$;

create or replace function public.can_view_member_checklist_performance(p_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p_profile_id = public.current_volunteer_profile_id()
    or public.has_effective_permission('event.checklist.manage', 'global', null)
    or public.has_effective_permission('event.checklist.review', 'global', null)
    or exists (
      select 1
      from public.task_performance_metrics metric
      where metric.volunteer_profile_id = p_profile_id
        and public.has_effective_permission('event.checklist.review', 'department', metric.department_id)
    )
$$;

create or replace function public.get_member_checklist_performance_timeline(
  p_profile_id uuid,
  p_from_date date default null,
  p_to_date date default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_result jsonb;
begin
  if not public.can_view_member_checklist_performance(p_profile_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'eventId', row_data.event_id,
    'eventTitle', row_data.event_title,
    'eventDate', row_data.event_date,
    'departmentName', row_data.department_name,
    'positionName', row_data.position_name,
    'departmentRole', row_data.department_role,
    'assignedTasks', row_data.assigned_tasks,
    'completedTasks', row_data.completed_tasks,
    'approvedTasks', row_data.approved_tasks,
    'delayedTasks', row_data.delayed_tasks,
    'rejectedTasks', row_data.rejected_tasks,
    'revisionCount', row_data.revision_count,
    'totalWeight', row_data.total_weight,
    'approvedWeight', row_data.approved_weight,
    'averageCompletionSeconds', row_data.average_completion_seconds
  ) order by row_data.event_date desc, row_data.department_name), '[]'::jsonb)
  into v_result
  from (
    select
      metric.event_id,
      event.title as event_title,
      event.event_date,
      department.name as department_name,
      coalesce(max(metric.position_name_snapshot), 'Member') as position_name,
      coalesce(max(metric.department_role_snapshot), 'member') as department_role,
      count(*) as assigned_tasks,
      count(*) filter (where metric.completed_at is not null) as completed_tasks,
      count(*) filter (where metric.approval_status = 'approved') as approved_tasks,
      count(*) filter (where metric.was_late) as delayed_tasks,
      count(*) filter (where metric.rejected_count > 0 or metric.revision_count > 0) as rejected_tasks,
      coalesce(sum(metric.revision_count), 0) as revision_count,
      coalesce(sum(metric.performance_weight), 0) as total_weight,
      coalesce(sum(metric.performance_weight) filter (where metric.approval_status = 'approved'), 0) as approved_weight,
      coalesce(round(avg(extract(epoch from (metric.completed_at - metric.assigned_at))) filter (where metric.completed_at is not null)), 0) as average_completion_seconds
    from public.task_performance_metrics metric
    join public.events event on event.id = metric.event_id
    join public.club_departments department on department.id = metric.department_id
    where metric.volunteer_profile_id = p_profile_id
      and (p_from_date is null or event.event_date >= p_from_date)
      and (p_to_date is null or event.event_date <= p_to_date)
      and (
        p_profile_id = public.current_volunteer_profile_id()
        or public.has_effective_permission('event.checklist.manage', 'global', null)
        or public.has_effective_permission('event.checklist.review', 'global', null)
        or public.has_effective_permission('event.checklist.review', 'department', metric.department_id)
      )
    group by metric.event_id, event.id, department.id
  ) row_data;
  return v_result;
end;
$$;

create or replace function public.get_member_position_review_foundation(
  p_profile_id uuid,
  p_from_date date,
  p_to_date date,
  p_period_label text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_profile public.volunteer_profiles%rowtype;
  v_position_name text;
  v_position_slug text;
  v_attendance_total bigint;
  v_attendance_present bigint;
  v_attendance_absent bigint;
  v_task_assigned bigint;
  v_task_completed bigint;
  v_task_approved bigint;
  v_task_delayed bigint;
  v_task_rejected bigint;
  v_revision_count bigint;
  v_total_weight bigint;
  v_approved_weight bigint;
  v_average_completion numeric;
  v_events_participated bigint;
  v_timeline jsonb;
begin
  if p_from_date is null or p_to_date is null or p_to_date < p_from_date then
    raise exception 'A valid review period is required' using errcode = '22023';
  end if;
  if not public.can_view_member_checklist_performance(p_profile_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select * into v_profile from public.volunteer_profiles where id = p_profile_id;
  if not found then return null; end if;

  select position.name, position.slug
  into v_position_name, v_position_slug
  from public.volunteer_club_positions assignment
  join public.club_positions position on position.id = assignment.club_position_id
  where assignment.volunteer_profile_id = p_profile_id
    and assignment.term_start <= p_to_date
    and coalesce(assignment.term_end, p_to_date) >= p_from_date
    and assignment.status in ('active', 'completed')
  order by assignment.is_primary desc, assignment.term_start desc
  limit 1;

  select
    count(*) filter (where record.attendance_status in ('present', 'absent')),
    count(*) filter (where record.attendance_status = 'present'),
    count(*) filter (where record.attendance_status = 'absent')
  into v_attendance_total, v_attendance_present, v_attendance_absent
  from public.volunteer_attendance_records record
  join public.volunteer_department_attendance_events attendance_event
    on attendance_event.id = record.attendance_event_id
  where record.volunteer_profile_id = p_profile_id
    and attendance_event.event_date between p_from_date and p_to_date;

  select
    count(*),
    count(*) filter (where metric.completed_at is not null),
    count(*) filter (where metric.approval_status = 'approved'),
    count(*) filter (where metric.was_late),
    count(*) filter (where metric.rejected_count > 0 or metric.revision_count > 0),
    coalesce(sum(metric.revision_count), 0),
    coalesce(sum(metric.performance_weight), 0),
    coalesce(sum(metric.performance_weight) filter (where metric.approval_status = 'approved'), 0),
    coalesce(round(avg(extract(epoch from (metric.completed_at - metric.assigned_at))) filter (where metric.completed_at is not null)), 0)
  into
    v_task_assigned, v_task_completed, v_task_approved, v_task_delayed,
    v_task_rejected, v_revision_count, v_total_weight, v_approved_weight,
    v_average_completion
  from public.task_performance_metrics metric
  join public.events event on event.id = metric.event_id
  where metric.volunteer_profile_id = p_profile_id
    and event.event_date between p_from_date and p_to_date;

  select count(distinct participated.event_id)
  into v_events_participated
  from (
    select metric.event_id
    from public.task_performance_metrics metric
    join public.events event on event.id = metric.event_id
    where metric.volunteer_profile_id = p_profile_id
      and event.event_date between p_from_date and p_to_date
    union
    select duty.event_id
    from public.event_volunteer_assignments duty
    join public.events event on event.id = duty.event_id
    where duty.volunteer_profile_id = p_profile_id
      and duty.status <> 'cancelled'
      and event.event_date between p_from_date and p_to_date
    union
    select attendance_event.event_id
    from public.volunteer_attendance_records record
    join public.volunteer_department_attendance_events attendance_event on attendance_event.id = record.attendance_event_id
    where record.volunteer_profile_id = p_profile_id
      and record.attendance_status = 'present'
      and attendance_event.event_id is not null
      and attendance_event.event_date between p_from_date and p_to_date
  ) participated;

  v_timeline := public.get_member_checklist_performance_timeline(p_profile_id, p_from_date, p_to_date);

  return jsonb_build_object(
    'profileId', v_profile.id,
    'memberName', v_profile.full_name,
    'periodLabel', coalesce(nullif(btrim(coalesce(p_period_label, '')), ''), format('%s to %s', p_from_date, p_to_date)),
    'fromDate', p_from_date,
    'toDate', p_to_date,
    'positionName', coalesce(v_position_name, 'No position snapshot'),
    'positionSlug', v_position_slug,
    'attendance', jsonb_build_object(
      'total', coalesce(v_attendance_total, 0),
      'present', coalesce(v_attendance_present, 0),
      'absent', coalesce(v_attendance_absent, 0),
      'attendanceRate', case when coalesce(v_attendance_total, 0) = 0 then 0 else round(100.0 * v_attendance_present / v_attendance_total, 2) end
    ),
    'taskPerformance', jsonb_build_object(
      'assignedTasks', coalesce(v_task_assigned, 0),
      'completedTasks', coalesce(v_task_completed, 0),
      'approvedTasks', coalesce(v_task_approved, 0),
      'delayedTasks', coalesce(v_task_delayed, 0),
      'rejectedTasks', coalesce(v_task_rejected, 0),
      'revisionCount', coalesce(v_revision_count, 0),
      'averageCompletionSeconds', coalesce(v_average_completion, 0),
      'approvalRate', case when coalesce(v_task_assigned, 0) = 0 then 0 else round(100.0 * v_task_approved / v_task_assigned, 2) end,
      'totalWeight', coalesce(v_total_weight, 0),
      'approvedWeight', coalesce(v_approved_weight, 0)
    ),
    'contribution', jsonb_build_object(
      'eventsParticipated', coalesce(v_events_participated, 0)
    ),
    'timeline', v_timeline
  );
end;
$$;

alter table public.event_department_responsibility_history enable row level security;
revoke all on public.event_department_responsibility_history from anon, authenticated;
grant select on public.event_department_responsibility_history to authenticated;

create policy event_department_responsibility_history_select_policy
on public.event_department_responsibility_history for select to authenticated
using (
  public.can_manage_event_checklist(event_id)
  or public.can_review_event_checklist(event_id)
  or public.is_event_checklist_panel_viewer()
  or public.is_event_checklist_department_member(department_id)
);

revoke all on function public.can_accept_event_checklist_responsibility(uuid) from public;
revoke all on function public.accept_event_checklist_responsibility(uuid) from public;
revoke all on function public.request_event_checklist_responsibility_modification(uuid, text) from public;
revoke all on function public.reopen_event_checklist_responsibility(uuid, text) from public;
revoke all on function public.set_event_checklist_template_item_weight(uuid, text, integer) from public;
revoke all on function public.set_event_checklist_task_weight(uuid, text, integer) from public;
revoke all on function public.get_event_checklist_responsibilities(uuid) from public;
revoke all on function public.can_view_member_checklist_performance(uuid) from public;
revoke all on function public.get_member_checklist_performance_timeline(uuid, date, date) from public;
revoke all on function public.get_member_position_review_foundation(uuid, date, date, text) from public;

grant execute on function public.can_accept_event_checklist_responsibility(uuid) to authenticated;
grant execute on function public.accept_event_checklist_responsibility(uuid) to authenticated;
grant execute on function public.request_event_checklist_responsibility_modification(uuid, text) to authenticated;
grant execute on function public.reopen_event_checklist_responsibility(uuid, text) to authenticated;
grant execute on function public.set_event_checklist_template_item_weight(uuid, text, integer) to authenticated;
grant execute on function public.set_event_checklist_task_weight(uuid, text, integer) to authenticated;
grant execute on function public.get_event_checklist_responsibilities(uuid) to authenticated;
grant execute on function public.can_view_member_checklist_performance(uuid) to authenticated;
grant execute on function public.get_member_checklist_performance_timeline(uuid, date, date) to authenticated;
grant execute on function public.get_member_position_review_foundation(uuid, date, date, text) to authenticated;
