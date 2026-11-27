-- Phase 6.1 security and integrity hardening.

insert into public.club_position_permission_policies (
  club_position_slug, permission_id, effect, scope_rule, requires_approval, approval_policy_key
)
select position.slug, permission.id, 'allow', 'global', false, null
from public.club_positions position
cross join public.system_permissions permission
where position.is_core_panel = true
  and position.status = 'active'
  and permission.permission_key in ('event.checklist.manage', 'event.checklist.review')
on conflict (club_position_slug, permission_id, scope_rule) where is_active = true
do update set
  effect = excluded.effect,
  requires_approval = false,
  approval_policy_key = null,
  is_active = true,
  updated_at = now();

insert into public.department_role_permission_policies (
  department_role, permission_id, effect, scope_rule, requires_approval, approval_policy_key
)
select role_name, permission.id, 'allow', 'own_department', false, null
from public.system_permissions permission
cross join (values ('department_head'), ('deputy_head')) roles(role_name)
where permission.permission_key = 'event.checklist.review'
on conflict (department_role, permission_id, scope_rule) where is_active = true
do update set
  effect = excluded.effect,
  requires_approval = false,
  approval_policy_key = null,
  is_active = true,
  updated_at = now();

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
      and (
        public.can_review_event_checklist(p_task.event_id)
        or public.has_effective_permission('event.checklist.review', 'department', p_task.department_id)
      )
    )
$$;

create or replace function public.can_review_event_task(p_task_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_task public.event_department_tasks%rowtype;
begin
  select * into v_task from public.event_department_tasks where id = p_task_id;
  if not found then return false; end if;
  return public.cm5c1_can_review_task(v_task);
end;
$$;

create or replace function public.prevent_archived_checklist_template_use()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if new.template_id is not null and not exists (
    select 1
    from public.event_checklist_templates template
    where template.id = new.template_id
      and template.template_status = 'active'
  ) then
    raise exception 'Archived checklist templates cannot be loaded' using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists prevent_archived_checklist_template_use_trigger on public.event_checklist_instances;
create trigger prevent_archived_checklist_template_use_trigger
before insert on public.event_checklist_instances
for each row execute function public.prevent_archived_checklist_template_use();

drop trigger if exists event_checklist_task_status_history_trigger on public.event_task_assignments;
create trigger event_checklist_task_status_history_trigger
after insert or update on public.event_task_assignments
for each row execute function public.record_event_checklist_status_history();

create or replace function public.sync_task_performance_from_submission()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  update public.task_performance_metrics
  set first_submitted_at = coalesce(first_submitted_at, new.submitted_at),
      revision_count = (
        select count(*)::integer
        from public.event_task_submission_history history
        where history.task_id = new.task_id
          and history.new_status = 'revision_requested'
      ),
      approval_status = case new.submission_status
        when 'submitted' then 'submitted'
        when 'under_review' then 'under_review'
        when 'revision_requested' then 'revision_required'
        when 'approved' then 'approved'
        else approval_status
      end,
      approved_by = case when new.submission_status = 'approved' then new.reviewed_by else approved_by end,
      reviewed_at = case when new.submission_status in ('approved', 'revision_requested') then new.reviewed_at else reviewed_at end
  where task_id = new.task_id;
  return new;
end;
$$;

create or replace function public.sync_delayed_task_performance()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if new.is_delayed = true and new.event_department_task_id is not null then
    update public.task_performance_metrics
    set was_late = true,
        delay_seconds = greatest(coalesce(new.delay_seconds, 0), delay_seconds),
        deadline = new.due_at
    where task_id = new.event_department_task_id;
  end if;
  return new;
end;
$$;

drop trigger if exists sync_delayed_task_performance_trigger on public.event_task_assignments;
create trigger sync_delayed_task_performance_trigger
after update of is_delayed, delay_seconds on public.event_task_assignments
for each row execute function public.sync_delayed_task_performance();

revoke all on function public.can_review_event_task(uuid) from public;
grant execute on function public.can_review_event_task(uuid) to authenticated;
