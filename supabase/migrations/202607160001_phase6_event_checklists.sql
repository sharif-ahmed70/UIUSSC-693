-- Phase 6: Event checklist templates and department task workflow.
-- Extends the existing CM-5 event operation/task system; it does not replace it.

insert into public.system_permissions (
  permission_key,
  module_key,
  name,
  description,
  risk_level,
  supports_global_scope,
  supports_department_scope,
  supports_event_scope,
  supports_record_scope
)
values
  ('event.checklist.manage', 'events', 'Manage event checklists', 'Load, edit, and publish event checklist templates.', 'sensitive', true, false, true, false),
  ('event.checklist.update', 'events', 'Update event checklist tasks', 'Update checklist tasks assigned to an approved department membership.', 'normal', false, true, true, true),
  ('event.checklist.review', 'events', 'Review event checklist tasks', 'Review and approve submitted event checklist work.', 'sensitive', true, false, true, true)
on conflict (permission_key) do update set
  name = excluded.name,
  description = excluded.description,
  risk_level = excluded.risk_level,
  supports_global_scope = excluded.supports_global_scope,
  supports_department_scope = excluded.supports_department_scope,
  supports_event_scope = excluded.supports_event_scope,
  supports_record_scope = excluded.supports_record_scope,
  updated_at = now();

insert into public.platform_role_permission_policies (platform_role, permission_id, effect, scope_rule)
select 'super_admin', id, 'allow', 'global'
from public.system_permissions
where permission_key in ('event.checklist.manage', 'event.checklist.review')
on conflict (platform_role, permission_id, scope_rule) where is_active = true
do update set effect = excluded.effect, is_active = true, updated_at = now();

insert into public.club_position_permission_policies (
  club_position_slug,
  permission_id,
  effect,
  scope_rule,
  requires_approval,
  approval_policy_key
)
select 'president', id, 'allow', 'global', false, null
from public.system_permissions
where permission_key in ('event.checklist.manage', 'event.checklist.review')
on conflict (club_position_slug, permission_id, scope_rule) where is_active = true
do update set
  effect = excluded.effect,
  requires_approval = false,
  approval_policy_key = null,
  is_active = true,
  updated_at = now();

insert into public.department_role_permission_policies (department_role, permission_id, effect, scope_rule)
select role_name, permission.id, 'allow', 'own_department'
from public.system_permissions permission
cross join (values ('department_head'), ('deputy_head'), ('executive')) roles(role_name)
where permission.permission_key = 'event.checklist.update'
on conflict (department_role, permission_id, scope_rule) where is_active = true
do update set effect = excluded.effect, is_active = true, updated_at = now();

create table if not exists public.event_checklist_templates (
  id uuid primary key default gen_random_uuid(),
  event_type text not null unique,
  title text not null,
  description text,
  created_by uuid references public.volunteer_profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint event_checklist_templates_type_check check (btrim(event_type) <> ''),
  constraint event_checklist_templates_title_check check (btrim(title) <> '')
);

create table if not exists public.event_checklist_items (
  id uuid primary key default gen_random_uuid(),
  template_id uuid not null references public.event_checklist_templates(id) on delete cascade,
  task_title text not null,
  task_description text,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  priority text not null default 'normal',
  default_deadline_days integer not null default 0,
  serial_number integer not null,
  is_required boolean not null default true,
  created_at timestamptz not null default now(),
  constraint event_checklist_items_title_check check (btrim(task_title) <> ''),
  constraint event_checklist_items_priority_check check (priority in ('low', 'normal', 'high', 'urgent')),
  constraint event_checklist_items_deadline_check check (default_deadline_days >= 0),
  constraint event_checklist_items_serial_check check (serial_number > 0),
  unique (template_id, serial_number)
);

create table if not exists public.event_checklist_instances (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null unique references public.events(id) on delete restrict,
  template_id uuid references public.event_checklist_templates(id) on delete set null,
  checklist_status text not null default 'draft',
  created_by uuid references public.volunteer_profiles(id) on delete set null,
  published_by uuid references public.volunteer_profiles(id) on delete set null,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint event_checklist_instances_status_check check (checklist_status in ('draft', 'published', 'completed', 'archived'))
);

create table if not exists public.event_task_assignments (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete restrict,
  checklist_instance_id uuid not null references public.event_checklist_instances(id) on delete cascade,
  checklist_item_id uuid references public.event_checklist_items(id) on delete set null,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  assigned_to_profile_id uuid references public.volunteer_profiles(id) on delete set null,
  event_department_task_id uuid unique references public.event_department_tasks(id) on delete set null,
  task_title text not null,
  task_description text,
  priority text not null default 'normal',
  due_at timestamptz,
  serial_number integer not null,
  is_required boolean not null default true,
  status text not null default 'pending',
  completed_by_profile_id uuid references public.volunteer_profiles(id) on delete set null,
  completed_at timestamptz,
  approved_by_profile_id uuid references public.volunteer_profiles(id) on delete set null,
  approved_at timestamptz,
  rejected_at timestamptz,
  delay_seconds bigint,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint event_task_assignments_title_check check (btrim(task_title) <> ''),
  constraint event_task_assignments_priority_check check (priority in ('low', 'normal', 'high', 'urgent')),
  constraint event_task_assignments_serial_check check (serial_number > 0),
  constraint event_task_assignments_status_check check (status in ('pending', 'in_progress', 'submitted', 'approved', 'rejected')),
  unique (checklist_instance_id, serial_number)
);

create index if not exists event_checklist_items_template_idx on public.event_checklist_items (template_id, serial_number);
create index if not exists event_checklist_instances_event_idx on public.event_checklist_instances (event_id);
create index if not exists event_task_assignments_event_idx on public.event_task_assignments (event_id, serial_number);
create index if not exists event_task_assignments_department_idx on public.event_task_assignments (department_id, status);
create index if not exists event_task_assignments_profile_idx on public.event_task_assignments (assigned_to_profile_id, status);

drop trigger if exists set_event_checklist_templates_updated_at on public.event_checklist_templates;
create trigger set_event_checklist_templates_updated_at
before update on public.event_checklist_templates
for each row execute function public.set_updated_at();

drop trigger if exists set_event_checklist_instances_updated_at on public.event_checklist_instances;
create trigger set_event_checklist_instances_updated_at
before update on public.event_checklist_instances
for each row execute function public.set_updated_at();

drop trigger if exists set_event_task_assignments_updated_at on public.event_task_assignments;
create trigger set_event_task_assignments_updated_at
before update on public.event_task_assignments
for each row execute function public.set_updated_at();

create or replace function public.can_manage_event_checklist(p_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.has_effective_permission('event.checklist.manage', 'global', null)
      or public.has_effective_permission('event.checklist.manage', 'event', p_event_id)
$$;

create or replace function public.can_review_event_checklist(p_event_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.has_effective_permission('event.checklist.review', 'global', null)
      or public.has_effective_permission('event.checklist.review', 'event', p_event_id)
$$;

create or replace function public.cm5c1_can_review_task(p_task public.event_department_tasks)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select public.cm5b_has_task_permission('tasks.review', p_task.event_id, p_task.department_id)
    or public.cm5b_is_department_task_manager(p_task.department_id)
    or (
      exists (
        select 1
        from public.event_task_assignments checklist_task
        where checklist_task.event_department_task_id = p_task.id
      )
      and public.can_review_event_checklist(p_task.event_id)
    )
$$;
create or replace function public.is_event_checklist_panel_viewer()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select exists (
    select 1
    from public.volunteer_club_positions assignment
    join public.club_positions position on position.id = assignment.club_position_id
    where assignment.volunteer_profile_id = public.current_volunteer_profile_id()
      and assignment.status = 'active'
      and position.status = 'active'
      and position.is_core_panel = true
  )
$$;

create or replace function public.is_event_checklist_department_member(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select (
    public.has_effective_permission('event.checklist.update', 'department', p_department_id)
    and exists (
      select 1
      from public.volunteer_department_memberships membership
      where membership.volunteer_profile_id = public.current_volunteer_profile_id()
        and membership.department_id = p_department_id
        and membership.membership_status = 'approved'
    )
  )
$$;

create or replace function public.load_event_checklist_template(p_event_id uuid, p_event_type text default 'blood_donation')
returns table(checklist_instance_id uuid, checklist_status text, task_count integer)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_template public.event_checklist_templates%rowtype;
  v_instance public.event_checklist_instances%rowtype;
  v_event public.events%rowtype;
  v_count integer;
begin
  if v_actor is null or not public.can_manage_event_checklist(p_event_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select * into v_event from public.events where id = p_event_id;
  if not found then
    raise exception 'Event not found' using errcode = '02000';
  end if;

  select * into v_template
  from public.event_checklist_templates
  where event_type = lower(btrim(p_event_type));
  if not found then
    raise exception 'Checklist template not found' using errcode = '02000';
  end if;

  select * into v_instance
  from public.event_checklist_instances
  where event_id = p_event_id
  for update;

  if found then
    raise exception 'This event already has a checklist' using errcode = '23505';
  end if;


  insert into public.event_checklist_instances (event_id, template_id, checklist_status, created_by)
  values (p_event_id, v_template.id, 'draft', v_actor)
  returning * into v_instance;

  insert into public.event_task_assignments (
    event_id,
    checklist_instance_id,
    checklist_item_id,
    department_id,
    assigned_to_profile_id,
    task_title,
    task_description,
    priority,
    due_at,
    serial_number,
    is_required
  )
  select
    p_event_id,
    v_instance.id,
    item.id,
    item.department_id,
    null,
    item.task_title,
    coalesce(item.task_description, ''),
    item.priority,
    (v_event.event_date::timestamp + time '17:00') - make_interval(days => item.default_deadline_days),
    item.serial_number,
    item.is_required
  from public.event_checklist_items item
  where item.template_id = v_template.id
  order by item.serial_number;

  get diagnostics v_count = row_count;
  perform public.write_club_audit_log(
    'event.checklist.load_template',
    'event_checklist_instance',
    v_instance.id,
    null,
    jsonb_build_object('event_id', p_event_id, 'template_id', v_template.id, 'task_count', v_count)
  );

  return query select v_instance.id, v_instance.checklist_status, v_count;
end;
$$;

create or replace function public.add_event_checklist_task(
  p_event_id uuid,
  p_task_title text,
  p_task_description text,
  p_department_id uuid,
  p_priority text default 'normal',
  p_due_at timestamptz default null,
  p_assigned_to_profile_id uuid default null,
  p_is_required boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_instance public.event_checklist_instances%rowtype;
  v_assignment public.event_task_assignments%rowtype;
  v_serial integer;
begin
  if not public.can_manage_event_checklist(p_event_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  if p_priority not in ('low', 'normal', 'high', 'urgent') or nullif(btrim(p_task_title), '') is null then
    raise exception 'Invalid checklist task' using errcode = '22023';
  end if;

  select * into v_instance
  from public.event_checklist_instances
  where event_id = p_event_id
  for update;
  if not found or v_instance.checklist_status <> 'draft' then
    raise exception 'Draft checklist not found' using errcode = '55000';
  end if;

  if p_assigned_to_profile_id is not null and not exists (
    select 1 from public.volunteer_department_memberships
    where volunteer_profile_id = p_assigned_to_profile_id
      and department_id = p_department_id
      and membership_status = 'approved'
  ) then
    raise exception 'Assignee must be an approved department member' using errcode = '42501';
  end if;

  select coalesce(max(serial_number), 0) + 1 into v_serial
  from public.event_task_assignments
  where checklist_instance_id = v_instance.id;

  insert into public.event_task_assignments (
    event_id, checklist_instance_id, department_id, assigned_to_profile_id,
    task_title, task_description, priority, due_at, serial_number, is_required
  )
  values (
    p_event_id, v_instance.id, p_department_id, p_assigned_to_profile_id,
    btrim(p_task_title), coalesce(btrim(p_task_description), ''), p_priority,
    p_due_at, v_serial, coalesce(p_is_required, true)
  )
  returning * into v_assignment;

  perform public.write_club_audit_log(
    'event.checklist.task_create',
    'event_task_assignment',
    v_assignment.id,
    p_department_id,
    jsonb_build_object('event_id', p_event_id, 'serial_number', v_serial)
  );
  return v_assignment.id;
end;
$$;

create or replace function public.update_event_checklist_task(
  p_assignment_id uuid,
  p_task_title text,
  p_task_description text,
  p_department_id uuid,
  p_priority text,
  p_due_at timestamptz,
  p_assigned_to_profile_id uuid default null,
  p_is_required boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_assignment public.event_task_assignments%rowtype;
  v_instance public.event_checklist_instances%rowtype;
begin
  select * into v_assignment from public.event_task_assignments where id = p_assignment_id for update;
  if not found or not public.can_manage_event_checklist(v_assignment.event_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into v_instance from public.event_checklist_instances where id = v_assignment.checklist_instance_id;
  if v_instance.checklist_status <> 'draft' then
    raise exception 'Published checklist tasks cannot be structurally edited' using errcode = '55000';
  end if;
  if p_priority not in ('low', 'normal', 'high', 'urgent') or nullif(btrim(p_task_title), '') is null then
    raise exception 'Invalid checklist task' using errcode = '22023';
  end if;
  if p_assigned_to_profile_id is not null and not exists (
    select 1 from public.volunteer_department_memberships
    where volunteer_profile_id = p_assigned_to_profile_id
      and department_id = p_department_id
      and membership_status = 'approved'
  ) then
    raise exception 'Assignee must be an approved department member' using errcode = '42501';
  end if;

  update public.event_task_assignments
  set task_title = btrim(p_task_title),
      task_description = coalesce(btrim(p_task_description), ''),
      department_id = p_department_id,
      priority = p_priority,
      due_at = p_due_at,
      assigned_to_profile_id = p_assigned_to_profile_id,
      is_required = coalesce(p_is_required, true)
  where id = p_assignment_id;

  perform public.write_club_audit_log(
    'event.checklist.task_update',
    'event_task_assignment',
    p_assignment_id,
    p_department_id,
    jsonb_build_object('event_id', v_assignment.event_id, 'previous_department_id', v_assignment.department_id)
  );
  return p_assignment_id;
end;
$$;

create or replace function public.remove_event_checklist_task(p_assignment_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_assignment public.event_task_assignments%rowtype;
  v_instance public.event_checklist_instances%rowtype;
begin
  select * into v_assignment from public.event_task_assignments where id = p_assignment_id for update;
  if not found or not public.can_manage_event_checklist(v_assignment.event_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into v_instance from public.event_checklist_instances where id = v_assignment.checklist_instance_id;
  if v_instance.checklist_status <> 'draft' then
    raise exception 'Published checklist tasks cannot be removed' using errcode = '55000';
  end if;

  delete from public.event_task_assignments where id = p_assignment_id;
  update public.event_task_assignments existing
  set serial_number = ordered.new_serial
  from (
    select id, row_number() over (order by serial_number, created_at)::integer as new_serial
    from public.event_task_assignments
    where checklist_instance_id = v_instance.id
  ) ordered
  where existing.id = ordered.id;

  perform public.write_club_audit_log(
    'event.checklist.task_remove',
    'event_checklist_instance',
    v_instance.id,
    v_assignment.department_id,
    jsonb_build_object('event_id', v_assignment.event_id, 'task_title', v_assignment.task_title)
  );
  return p_assignment_id;
end;
$$;

create or replace function public.publish_event_checklist(p_event_id uuid)
returns table(checklist_instance_id uuid, published_task_count integer)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_instance public.event_checklist_instances%rowtype;
  v_operation public.club_event_operations%rowtype;
  v_event public.events%rowtype;
  v_item public.event_task_assignments%rowtype;
  v_department_assignment public.event_department_assignments%rowtype;
  v_task public.event_department_tasks%rowtype;
  v_member record;
  v_count integer := 0;
begin
  if v_actor is null or not public.can_manage_event_checklist(p_event_id) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select * into v_instance from public.event_checklist_instances where event_id = p_event_id for update;
  if not found or v_instance.checklist_status <> 'draft' then
    raise exception 'Draft checklist not found' using errcode = '55000';
  end if;
  if not exists (select 1 from public.event_task_assignments where checklist_instance_id = v_instance.id) then
    raise exception 'Checklist must contain at least one task' using errcode = '22023';
  end if;

  select * into v_operation from public.club_event_operations where event_id = p_event_id for update;
  select * into v_event from public.events where id = p_event_id;
  if not found or v_operation.id is null then
    raise exception 'Event operation not found' using errcode = '02000';
  end if;

  for v_item in
    select * from public.event_task_assignments
    where checklist_instance_id = v_instance.id
    order by serial_number
  loop
    select * into v_department_assignment
    from public.event_department_assignments
    where event_id = p_event_id
      and department_id = v_item.department_id
      and assignment_status <> 'cancelled'
    limit 1
    for update;

    if not found then
      insert into public.event_department_assignments (
        operation_id, event_id, department_id, is_lead_department, lead_profile_id,
        assignment_title, responsibility_brief, assigned_by, due_at, assignment_status
      )
      values (
        v_operation.id, p_event_id, v_item.department_id, false, v_item.assigned_to_profile_id,
        'Master checklist responsibilities',
        'Department tasks published from the event master checklist.',
        v_actor, v_item.due_at, 'assigned'
      )
      returning * into v_department_assignment;

      insert into public.event_department_assignment_history (
        assignment_id, operation_id, event_id, department_id, previous_status, new_status, changed_by, reason
      )
      values (
        v_department_assignment.id, v_operation.id, p_event_id, v_item.department_id,
        null, 'assigned', v_actor, 'Created by event checklist publication'
      );
    end if;

    insert into public.event_department_tasks (
      event_department_assignment_id, event_id, department_id, title, description,
      priority, task_status, progress_percent, due_at, created_by
    )
    values (
      v_department_assignment.id, p_event_id, v_item.department_id, v_item.task_title,
      v_item.task_description, v_item.priority, 'assigned', 0, v_item.due_at, v_actor
    )
    returning * into v_task;

    insert into public.event_task_status_history (
      task_id, event_department_assignment_id, event_id, department_id,
      previous_status, new_status, previous_progress, new_progress, actor_profile_id, reason
    )
    values (
      v_task.id, v_department_assignment.id, p_event_id, v_item.department_id,
      null, 'assigned', null, 0, v_actor, 'Published from event master checklist'
    );

    insert into public.event_task_assignees (
      task_id, volunteer_profile_id, assignment_role, assignment_status, assigned_by
    )
    select
      v_task.id,
      membership.volunteer_profile_id,
      case when membership.volunteer_profile_id = v_item.assigned_to_profile_id then 'primary' else 'contributor' end,
      'active',
      v_actor
    from public.volunteer_department_memberships membership
    where membership.department_id = v_item.department_id
      and membership.membership_status = 'approved'
    on conflict (task_id, volunteer_profile_id) where assignment_status = 'active' do nothing;

    update public.event_task_assignments
    set event_department_task_id = v_task.id
    where id = v_item.id;

    perform public.write_club_audit_log(
      'event.checklist.task_publish',
      'event_task_assignment',
      v_item.id,
      v_item.department_id,
      jsonb_build_object('event_id', p_event_id, 'event_department_task_id', v_task.id)
    );
    v_count := v_count + 1;
  end loop;

  update public.event_checklist_instances
  set checklist_status = 'published', published_by = v_actor, published_at = now()
  where id = v_instance.id;

  for v_member in
    select distinct membership.volunteer_profile_id
    from public.volunteer_department_memberships membership
    join public.event_task_assignments item on item.department_id = membership.department_id
    where item.checklist_instance_id = v_instance.id
      and membership.membership_status = 'approved'
  loop
    perform public.send_notification(
      v_member.volunteer_profile_id,
      'New event checklist tasks',
      format('You have new tasks for %s', v_event.title),
      'TASK',
      'NORMAL',
      'event_checklist',
      v_instance.id,
      '/staff/checklists'
    );
  end loop;

  perform public.write_club_audit_log(
    'event.checklist.publish',
    'event_checklist_instance',
    v_instance.id,
    null,
    jsonb_build_object('event_id', p_event_id, 'task_count', v_count)
  );
  return query select v_instance.id, v_count;
end;
$$;

create or replace function public.sync_event_checklist_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_checklist public.event_task_assignments%rowtype;
begin
  select * into v_checklist
  from public.event_task_assignments
  where event_department_task_id = new.id
  for update;
  if not found then
    return new;
  end if;

  update public.event_task_assignments
  set status = case
        when new.task_status = 'completed' then 'approved'
        when new.task_status = 'ready_for_review' then 'submitted'
        when new.task_status = 'blocked' then 'rejected'
        when new.task_status in ('in_progress') or new.progress_percent > 0 then 'in_progress'
        else 'pending'
      end,
      completed_by_profile_id = case
        when new.task_status = 'ready_for_review' then coalesce(completed_by_profile_id, public.current_volunteer_profile_id())
        else completed_by_profile_id
      end,
      completed_at = case
        when new.task_status = 'ready_for_review' then coalesce(completed_at, now())
        else completed_at
      end,
      approved_at = case when new.task_status = 'completed' then coalesce(approved_at, now()) else approved_at end,
      delay_seconds = case
        when new.task_status in ('ready_for_review', 'completed') and v_checklist.due_at is not null
          then greatest(extract(epoch from (coalesce(v_checklist.completed_at, now()) - v_checklist.due_at))::bigint, 0)
        else delay_seconds
      end
  where id = v_checklist.id;
  return new;
end;
$$;

drop trigger if exists sync_event_checklist_from_task on public.event_department_tasks;
create trigger sync_event_checklist_from_task
after update of task_status, progress_percent on public.event_department_tasks
for each row execute function public.sync_event_checklist_assignment();

create or replace function public.sync_event_checklist_review()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_checklist public.event_task_assignments%rowtype;
begin
  select assignment.* into v_checklist
  from public.event_task_assignments assignment
  where assignment.event_department_task_id = new.task_id
  for update;
  if not found then
    return new;
  end if;

  if new.submission_status = 'approved' then
    update public.event_task_assignments
    set status = 'approved',
        approved_by_profile_id = new.reviewed_by,
        approved_at = coalesce(new.reviewed_at, now()),
        completed_by_profile_id = coalesce(completed_by_profile_id, new.submitted_by),
        completed_at = coalesce(completed_at, new.submitted_at),
        delay_seconds = case when due_at is null then 0 else greatest(extract(epoch from (coalesce(completed_at, new.submitted_at) - due_at))::bigint, 0) end
    where id = v_checklist.id;
  elsif new.submission_status = 'revision_requested' then
    update public.event_task_assignments
    set status = 'rejected', rejected_at = coalesce(new.reviewed_at, now())
    where id = v_checklist.id;
  elsif new.submission_status in ('submitted', 'under_review') then
    update public.event_task_assignments
    set status = 'submitted',
        completed_by_profile_id = coalesce(completed_by_profile_id, new.submitted_by),
        completed_at = coalesce(completed_at, new.submitted_at)
    where id = v_checklist.id;
  end if;
  return new;
end;
$$;

drop trigger if exists sync_event_checklist_from_submission on public.event_task_submissions;
create trigger sync_event_checklist_from_submission
after insert or update of submission_status on public.event_task_submissions
for each row execute function public.sync_event_checklist_review();

create or replace function public.notify_event_checklist_submission()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_checklist public.event_task_assignments%rowtype;
  v_event_title text;
  v_reviewer record;
begin
  if new.submission_status <> 'submitted' or (tg_op = 'UPDATE' and old.submission_status = new.submission_status) then
    return new;
  end if;

  select assignment.* into v_checklist
  from public.event_task_assignments assignment
  where assignment.event_department_task_id = new.task_id;
  if not found then
    return new;
  end if;
  select title into v_event_title from public.events where id = v_checklist.event_id;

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
      'Checklist task submitted',
      format('%s was submitted for %s', v_checklist.task_title, v_event_title),
      'TASK',
      'NORMAL',
      'event_checklist',
      v_checklist.id,
      format('/staff/tasks/%s', new.task_id)
    );
  end loop;
  return new;
end;
$$;

drop trigger if exists notify_event_checklist_submission_trigger on public.event_task_submissions;
create trigger notify_event_checklist_submission_trigger
after insert or update of submission_status on public.event_task_submissions
for each row execute function public.notify_event_checklist_submission();

create or replace function public.list_event_checklists()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_profile uuid := public.current_volunteer_profile_id();
  v_result jsonb;
begin
  if v_profile is null then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(row_data order by event_date desc), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
      'instanceId', instance.id,
      'eventId', instance.event_id,
      'eventTitle', event.title,
      'eventDate', event.event_date,
      'location', event.location,
      'status', instance.checklist_status,
      'taskCount', count(item.id),
      'approvedCount', count(item.id) filter (where item.status = 'approved'),
      'submittedCount', count(item.id) filter (where item.status = 'submitted'),
      'progressPercent', case when count(item.id) = 0 then 0 else round(100.0 * count(item.id) filter (where item.status = 'approved') / count(item.id)) end
    ) as row_data,
    event.event_date
    from public.event_checklist_instances instance
    join public.events event on event.id = instance.event_id
    join public.event_task_assignments item on item.checklist_instance_id = instance.id
    where public.can_manage_event_checklist(instance.event_id)
       or public.can_review_event_checklist(instance.event_id)
       or public.is_event_checklist_panel_viewer()
       or public.is_event_checklist_department_member(item.department_id)
    group by instance.id, event.id
  ) visible;
  return v_result;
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
  if not found then
    return null;
  end if;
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
    coalesce(jsonb_agg(
      jsonb_build_object(
        'id', item.id,
        'serialNumber', item.serial_number,
        'taskTitle', item.task_title,
        'taskDescription', item.task_description,
        'departmentId', item.department_id,
        'departmentName', department.name,
        'priority', item.priority,
        'dueAt', item.due_at,
        'isRequired', item.is_required,
        'status', item.status,
        'assignedToProfileId', item.assigned_to_profile_id,
        'assignedToName', assignee.full_name,
        'eventTaskId', item.event_department_task_id,
        'completedAt', item.completed_at,
        'approvedAt', item.approved_at,
        'delaySeconds', item.delay_seconds,
        'canUpdate', public.is_event_checklist_department_member(item.department_id)
          or v_can_manage
      )
      order by item.serial_number
    ), '[]'::jsonb),
    count(item.id),
    count(item.id) filter (where item.status = 'approved')
  into v_tasks, v_count, v_approved
  from public.event_task_assignments item
  join public.club_departments department on department.id = item.department_id
  left join public.volunteer_profiles assignee on assignee.id = item.assigned_to_profile_id
  where item.checklist_instance_id = v_instance.id
    and (
      v_can_manage
      or v_can_review
      or v_panel
      or public.is_event_checklist_department_member(item.department_id)
    );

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

alter table public.event_checklist_templates enable row level security;
alter table public.event_checklist_items enable row level security;
alter table public.event_checklist_instances enable row level security;
alter table public.event_task_assignments enable row level security;

revoke all on public.event_checklist_templates from anon, authenticated;
revoke all on public.event_checklist_items from anon, authenticated;
revoke all on public.event_checklist_instances from anon, authenticated;
revoke all on public.event_task_assignments from anon, authenticated;

revoke all on function public.can_manage_event_checklist(uuid) from public;
revoke all on function public.can_review_event_checklist(uuid) from public;
revoke all on function public.is_event_checklist_panel_viewer() from public;
revoke all on function public.is_event_checklist_department_member(uuid) from public;
revoke all on function public.load_event_checklist_template(uuid, text) from public;
revoke all on function public.add_event_checklist_task(uuid, text, text, uuid, text, timestamptz, uuid, boolean) from public;
revoke all on function public.update_event_checklist_task(uuid, text, text, uuid, text, timestamptz, uuid, boolean) from public;
revoke all on function public.remove_event_checklist_task(uuid) from public;
revoke all on function public.publish_event_checklist(uuid) from public;
revoke all on function public.list_event_checklists() from public;
revoke all on function public.get_event_checklist(uuid) from public;

grant execute on function public.can_manage_event_checklist(uuid) to authenticated;
grant execute on function public.can_review_event_checklist(uuid) to authenticated;
grant execute on function public.is_event_checklist_panel_viewer() to authenticated;
grant execute on function public.is_event_checklist_department_member(uuid) to authenticated;
grant execute on function public.load_event_checklist_template(uuid, text) to authenticated;
grant execute on function public.add_event_checklist_task(uuid, text, text, uuid, text, timestamptz, uuid, boolean) to authenticated;
grant execute on function public.update_event_checklist_task(uuid, text, text, uuid, text, timestamptz, uuid, boolean) to authenticated;
grant execute on function public.remove_event_checklist_task(uuid) to authenticated;
grant execute on function public.publish_event_checklist(uuid) to authenticated;
grant execute on function public.list_event_checklists() to authenticated;
grant execute on function public.get_event_checklist(uuid) to authenticated;

do $$
declare
  v_template_id uuid;
begin
  insert into public.event_checklist_templates (event_type, title, description)
  values (
    'blood_donation',
    'Blood Donation Campaign',
    'Reusable master checklist for UIUSSC blood donation campaigns.'
  )
  on conflict (event_type) do update set
    title = excluded.title,
    description = excluded.description,
    updated_at = now()
  returning id into v_template_id;

  delete from public.event_checklist_items where template_id = v_template_id;

  insert into public.event_checklist_items (
    template_id, task_title, task_description, department_id,
    priority, default_deadline_days, serial_number, is_required
  )
  select v_template_id, seed.task_title, seed.task_description, department.id,
    seed.priority, seed.deadline_days, seed.serial_number, true
  from (values
    (1, 'Blood Bank Communication', 'Coordinate availability, capacity, and campaign-day requirements with the partner blood bank.', 'public-relations', 'urgent', 21),
    (2, 'Partner Coordination', 'Coordinate external partners, confirmations, and communication follow-ups.', 'public-relations', 'high', 14),
    (3, 'Guest Management', 'Prepare guest communication, reception, and hospitality coordination.', 'public-relations', 'normal', 3),
    (4, 'Banner Design', 'Prepare and approve the campaign banner and required creative formats.', 'marketing', 'high', 14),
    (5, 'Social Media Promotion', 'Plan and execute the campaign social media publishing schedule.', 'marketing', 'high', 10),
    (6, 'Event Photography Promotion', 'Prepare event photography coverage and promotional publishing plan.', 'marketing', 'normal', 3),
    (7, 'Volunteer Recruitment', 'Recruit the required volunteers for all campaign workstreams.', 'volunteer-management', 'high', 10),
    (8, 'Duty Schedule', 'Create and communicate the volunteer duty roster.', 'volunteer-management', 'high', 5),
    (9, 'Volunteer Briefing', 'Conduct the pre-event volunteer briefing and confirm responsibilities.', 'volunteer-management', 'high', 1),
    (10, 'Venue Setup', 'Prepare the venue layout, stations, signage, and movement plan.', 'logistics', 'urgent', 1),
    (11, 'Equipment Arrangement', 'Arrange required equipment, furniture, power, and operational supplies.', 'logistics', 'high', 3),
    (12, 'Food/Refreshment', 'Arrange donor, guest, and volunteer refreshments.', 'logistics', 'normal', 2),
    (13, 'Attendance Collection', 'Prepare and operate the official attendance collection process.', 'event-management', 'high', 0),
    (14, 'Event Report', 'Compile the event summary, outcomes, issues, and recommendations.', 'event-management', 'high', 0),
    (15, 'Photo Archive', 'Organize approved event photos and supporting documentation for the archive.', 'event-management', 'normal', 0),
    (16, 'Budget Preparation', 'Prepare the campaign budget with the Treasurer and event leadership.', 'event-management', 'high', 14),
    (17, 'Expense Tracking', 'Track approved expenses and prepare the campaign financial record with the Treasurer.', 'event-management', 'high', 0)
  ) as seed(serial_number, task_title, task_description, department_slug, priority, deadline_days)
  join public.club_departments department on department.slug = seed.department_slug
  where department.status = 'active';
end;
$$;



