-- Phase 6.1: professional checklist execution, template management, and KPI-ready raw data.
-- Additive extension of Phase 6 and the existing CM-5 task/submission workflow.

alter table public.event_checklist_templates
  add column if not exists template_status text not null default 'active',
  add column if not exists source_template_id uuid references public.event_checklist_templates(id) on delete set null,
  add column if not exists archived_by uuid references public.volunteer_profiles(id) on delete set null,
  add column if not exists archived_at timestamptz;

alter table public.event_checklist_templates
  drop constraint if exists event_checklist_templates_status_check;
alter table public.event_checklist_templates
  add constraint event_checklist_templates_status_check
  check (template_status in ('active', 'archived'));

alter table public.event_task_assignments
  add column if not exists is_delayed boolean not null default false,
  add column if not exists delay_started_at timestamptz,
  add column if not exists last_delay_notification_at timestamptz;

update public.event_task_assignments
set status = 'revision_required'
where status = 'rejected';

alter table public.event_task_assignments
  drop constraint if exists event_task_assignments_status_check;
alter table public.event_task_assignments
  add constraint event_task_assignments_status_check
  check (status in ('pending', 'assigned', 'in_progress', 'submitted', 'under_review', 'approved', 'revision_required'));

create table if not exists public.event_checklist_task_status_history (
  id uuid primary key default gen_random_uuid(),
  event_task_assignment_id uuid not null references public.event_task_assignments(id) on delete cascade,
  event_id uuid not null references public.events(id) on delete restrict,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  previous_status text,
  new_status text not null,
  changed_by uuid references public.volunteer_profiles(id) on delete set null,
  changed_at timestamptz not null default now(),
  source_record_type text,
  source_record_id uuid,
  metadata jsonb not null default '{}'::jsonb
);

create table if not exists public.event_task_updates (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.event_department_tasks(id) on delete cascade,
  event_id uuid not null references public.events(id) on delete restrict,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  created_by uuid not null references public.volunteer_profiles(id) on delete restrict,
  update_note text not null,
  progress_percent integer,
  created_at timestamptz not null default now(),
  constraint event_task_updates_note_check check (btrim(update_note) <> ''),
  constraint event_task_updates_progress_check check (progress_percent is null or progress_percent between 0 and 100)
);

create table if not exists public.event_task_update_evidence_links (
  id uuid primary key default gen_random_uuid(),
  task_update_id uuid not null references public.event_task_updates(id) on delete cascade,
  evidence_type text not null default 'other',
  label text not null,
  url text not null,
  created_by uuid references public.volunteer_profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint event_task_update_evidence_type_check check (evidence_type in ('image', 'pdf', 'document', 'link', 'design', 'spreadsheet', 'presentation', 'photo', 'video', 'folder', 'other')),
  constraint event_task_update_evidence_label_check check (btrim(label) <> ''),
  constraint event_task_update_evidence_url_check check (btrim(url) <> '')
);

create table if not exists public.task_performance_metrics (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.event_department_tasks(id) on delete cascade,
  event_id uuid not null references public.events(id) on delete restrict,
  department_id uuid not null references public.club_departments(id) on delete restrict,
  volunteer_profile_id uuid not null references public.volunteer_profiles(id) on delete restrict,
  assigned_at timestamptz not null,
  started_at timestamptz,
  first_submitted_at timestamptz,
  completed_at timestamptz,
  deadline timestamptz,
  delay_seconds bigint not null default 0,
  was_late boolean not null default false,
  revision_count integer not null default 0,
  approval_status text not null default 'pending',
  approved_by uuid references public.volunteer_profiles(id) on delete set null,
  reviewed_at timestamptz,
  updated_at timestamptz not null default now(),
  constraint task_performance_metrics_delay_check check (delay_seconds >= 0),
  constraint task_performance_metrics_revision_check check (revision_count >= 0),
  constraint task_performance_metrics_approval_check check (approval_status in ('pending', 'submitted', 'under_review', 'approved', 'revision_required', 'cancelled')),
  unique (task_id, volunteer_profile_id)
);

create index if not exists checklist_task_status_history_assignment_idx
  on public.event_checklist_task_status_history (event_task_assignment_id, changed_at desc);
create index if not exists event_task_updates_task_idx
  on public.event_task_updates (task_id, created_at desc);
create index if not exists event_task_update_evidence_update_idx
  on public.event_task_update_evidence_links (task_update_id);
create index if not exists task_performance_metrics_profile_idx
  on public.task_performance_metrics (volunteer_profile_id, event_id);
create index if not exists task_performance_metrics_department_idx
  on public.task_performance_metrics (department_id, event_id);

drop trigger if exists set_task_performance_metrics_updated_at on public.task_performance_metrics;
create trigger set_task_performance_metrics_updated_at
before update on public.task_performance_metrics
for each row execute function public.set_updated_at();

create or replace function public.record_event_checklist_status_history()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_previous_status text;
begin
  if tg_op = 'INSERT' then
    v_previous_status := null;
  else
    v_previous_status := old.status;
    if old.status is not distinct from new.status then return new; end if;
  end if;

  insert into public.event_checklist_task_status_history (
    event_task_assignment_id, event_id, department_id, previous_status,
    new_status, changed_by, source_record_type, source_record_id, metadata
  )
  values (
    new.id, new.event_id, new.department_id, v_previous_status,
    new.status, public.current_volunteer_profile_id(),
    case when new.event_department_task_id is null then 'event_task_assignment' else 'event_department_task' end,
    coalesce(new.event_department_task_id, new.id),
    jsonb_build_object('is_delayed', new.is_delayed)
  );
  return new;
end;
$$;
drop trigger if exists event_checklist_task_status_history_trigger on public.event_task_assignments;
create trigger event_checklist_task_status_history_trigger
after insert or update of status on public.event_task_assignments
for each row execute function public.record_event_checklist_status_history();

create or replace function public.mark_published_checklist_task_assigned()
returns trigger
language plpgsql
set search_path = public, auth, pg_temp
as $$
begin
  if old.event_department_task_id is null and new.event_department_task_id is not null and new.status = 'pending' then
    new.status := 'assigned';
  end if;
  return new;
end;
$$;

drop trigger if exists mark_published_checklist_task_assigned_trigger on public.event_task_assignments;
create trigger mark_published_checklist_task_assigned_trigger
before update of event_department_task_id on public.event_task_assignments
for each row execute function public.mark_published_checklist_task_assigned();

create or replace function public.sync_event_checklist_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_checklist public.event_task_assignments%rowtype;
  v_submission_status text;
begin
  select * into v_checklist
  from public.event_task_assignments
  where event_department_task_id = new.id
  for update;
  if not found then return new; end if;

  select submission_status into v_submission_status
  from public.event_task_submissions
  where task_id = new.id
    and submission_status in ('submitted', 'under_review', 'revision_requested', 'approved')
  order by submission_number desc
  limit 1;

  update public.event_task_assignments
  set status = case
        when new.task_status = 'completed' or v_submission_status = 'approved' then 'approved'
        when v_submission_status = 'revision_requested' then 'revision_required'
        when v_submission_status = 'under_review' then 'under_review'
        when new.task_status = 'ready_for_review' or v_submission_status = 'submitted' then 'submitted'
        when new.task_status = 'in_progress' or new.progress_percent > 0 then 'in_progress'
        else 'assigned'
      end,
      completed_at = case
        when new.task_status in ('ready_for_review', 'completed') then coalesce(completed_at, now())
        else completed_at
      end,
      completed_by_profile_id = case
        when new.task_status in ('ready_for_review', 'completed') then coalesce(completed_by_profile_id, public.current_volunteer_profile_id())
        else completed_by_profile_id
      end,
      approved_at = case when new.task_status = 'completed' then coalesce(approved_at, now()) else approved_at end,
      is_delayed = due_at is not null and coalesce(completed_at, now()) > due_at,
      delay_started_at = case
        when due_at is not null and now() > due_at then coalesce(delay_started_at, due_at)
        else delay_started_at
      end,
      delay_seconds = case
        when due_at is not null and new.task_status in ('ready_for_review', 'completed')
          then greatest(extract(epoch from (coalesce(completed_at, now()) - due_at))::bigint, 0)
        else delay_seconds
      end
  where id = v_checklist.id;
  return new;
end;
$$;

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
  if not found then return new; end if;

  update public.event_task_assignments
  set status = case new.submission_status
        when 'approved' then 'approved'
        when 'revision_requested' then 'revision_required'
        when 'under_review' then 'under_review'
        when 'submitted' then 'submitted'
        else status
      end,
      completed_by_profile_id = case
        when new.submission_status in ('submitted', 'under_review', 'approved') then coalesce(completed_by_profile_id, new.submitted_by)
        else completed_by_profile_id
      end,
      completed_at = case
        when new.submission_status in ('submitted', 'under_review', 'approved') then coalesce(completed_at, new.submitted_at)
        else completed_at
      end,
      approved_by_profile_id = case when new.submission_status = 'approved' then new.reviewed_by else approved_by_profile_id end,
      approved_at = case when new.submission_status = 'approved' then coalesce(new.reviewed_at, now()) else approved_at end,
      rejected_at = case when new.submission_status = 'revision_requested' then coalesce(new.reviewed_at, now()) else rejected_at end,
      is_delayed = due_at is not null and coalesce(completed_at, new.submitted_at, now()) > due_at,
      delay_seconds = case
        when due_at is null then 0
        else greatest(extract(epoch from (coalesce(completed_at, new.submitted_at, now()) - due_at))::bigint, 0)
      end
  where id = v_checklist.id;
  return new;
end;
$$;

create or replace function public.begin_event_task_review(p_submission_id uuid)
returns table(submission_id uuid, submission_status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.cm5b_current_approved_profile();
  v_submission public.event_task_submissions%rowtype;
  v_task public.event_department_tasks%rowtype;
begin
  select * into v_submission from public.event_task_submissions where id = p_submission_id for update;
  if v_actor is null or not found then raise exception 'Submission not found' using errcode = '02000'; end if;
  select * into v_task from public.event_department_tasks where id = v_submission.task_id;
  if v_submission.submission_status <> 'submitted' then
    raise exception 'Only submitted work can enter review' using errcode = '22023';
  end if;
  if v_submission.submitted_by = v_actor or not public.cm5c1_can_review_task(v_task) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  update public.event_task_submissions
  set submission_status = 'under_review', reviewed_by = v_actor
  where id = p_submission_id
  returning * into v_submission;

  insert into public.event_task_submission_history (
    submission_id, task_id, previous_status, new_status, actor_profile_id, reason
  )
  values (v_submission.id, v_submission.task_id, 'submitted', 'under_review', v_actor, 'Review started');

  perform public.write_club_audit_log(
    'tasks.begin_review', 'event_task_submission', v_submission.id, v_task.department_id,
    jsonb_build_object('task_id', v_task.id)
  );
  return query select v_submission.id, v_submission.submission_status;
end;
$$;

create or replace function public.add_event_task_update(
  p_task_id uuid,
  p_update_note text,
  p_progress_percent integer default null,
  p_evidence_links jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.cm5b_current_approved_profile();
  v_task public.event_department_tasks%rowtype;
  v_update public.event_task_updates%rowtype;
  v_link jsonb;
  v_previous_status text;
  v_previous_progress integer;
begin
  select * into v_task from public.event_department_tasks where id = p_task_id for update;
  if v_actor is null or not found then raise exception 'Task not found' using errcode = '02000'; end if;
  if not public.cm5b_is_active_task_assignee(p_task_id) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if v_task.task_status in ('completed', 'cancelled') then raise exception 'Closed task cannot be updated' using errcode = '22023'; end if;
  if nullif(btrim(coalesce(p_update_note, '')), '') is null then raise exception 'Update note is required' using errcode = '22023'; end if;
  if p_progress_percent is not null and (p_progress_percent < 0 or p_progress_percent > 100) then
    raise exception 'Progress must be between 0 and 100' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_evidence_links, '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p_evidence_links, '[]'::jsonb)) > 10 then
    raise exception 'Evidence payload is invalid' using errcode = '22023';
  end if;

  insert into public.event_task_updates (task_id, event_id, department_id, created_by, update_note, progress_percent)
  values (v_task.id, v_task.event_id, v_task.department_id, v_actor, btrim(p_update_note), p_progress_percent)
  returning * into v_update;

  for v_link in select * from jsonb_array_elements(coalesce(p_evidence_links, '[]'::jsonb)) loop
    if not public.cm5c1_is_safe_evidence_url(v_link ->> 'url') then
      raise exception 'Evidence link is invalid' using errcode = '22023';
    end if;
    insert into public.event_task_update_evidence_links (
      task_update_id, evidence_type, label, url, created_by
    )
    values (
      v_update.id,
      coalesce(nullif(v_link ->> 'evidenceType', ''), 'link'),
      btrim(coalesce(v_link ->> 'label', 'Evidence')),
      btrim(v_link ->> 'url'),
      v_actor
    );
  end loop;

  v_previous_status := v_task.task_status;
  v_previous_progress := v_task.progress_percent;
  update public.event_department_tasks
  set task_status = case when task_status = 'assigned' then 'in_progress' else task_status end,
      started_at = case when task_status = 'assigned' then coalesce(started_at, now()) else started_at end,
      progress_percent = coalesce(p_progress_percent, progress_percent),
      updated_by = v_actor
  where id = v_task.id
  returning * into v_task;

  insert into public.event_task_status_history (
    task_id, event_department_assignment_id, event_id, department_id,
    previous_status, new_status, previous_progress, new_progress,
    actor_profile_id, reason, metadata
  )
  values (
    v_task.id, v_task.event_department_assignment_id, v_task.event_id, v_task.department_id,
    v_previous_status, v_task.task_status, v_previous_progress, v_task.progress_percent,
    v_actor, btrim(p_update_note), jsonb_build_object('task_update_id', v_update.id)
  );

  perform public.write_club_audit_log(
    'tasks.add_update', 'event_task_update', v_update.id, v_task.department_id,
    jsonb_build_object('task_id', v_task.id, 'progress', v_task.progress_percent)
  );
  return v_update.id;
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
  if new.assignment_status = 'active' then
    insert into public.task_performance_metrics (
      task_id, event_id, department_id, volunteer_profile_id, assigned_at,
      started_at, completed_at, deadline, delay_seconds, was_late, approval_status
    )
    values (
      new.task_id, v_task.event_id, v_task.department_id, new.volunteer_profile_id,
      coalesce(new.assigned_at, now()), v_task.started_at, v_task.completed_at, v_task.due_at,
      case when v_task.due_at is null or v_task.completed_at is null then 0 else greatest(extract(epoch from (v_task.completed_at - v_task.due_at))::bigint, 0) end,
      v_task.due_at is not null and coalesce(v_task.completed_at, now()) > v_task.due_at,
      case when v_task.task_status = 'completed' then 'approved' else 'pending' end
    )
    on conflict (task_id, volunteer_profile_id) do update set
      deadline = excluded.deadline,
      updated_at = now();
  elsif new.assignment_status = 'revoked' then
    update public.task_performance_metrics
    set approval_status = 'cancelled'
    where task_id = new.task_id and volunteer_profile_id = new.volunteer_profile_id;
  end if;
  return new;
end;
$$;

drop trigger if exists sync_task_performance_assignee_trigger on public.event_task_assignees;
create trigger sync_task_performance_assignee_trigger
after insert or update of assignment_status on public.event_task_assignees
for each row execute function public.sync_task_performance_from_assignee();

create or replace function public.sync_task_performance_from_task()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  update public.task_performance_metrics
  set started_at = coalesce(started_at, new.started_at),
      completed_at = coalesce(completed_at, new.completed_at),
      deadline = new.due_at,
      was_late = new.due_at is not null and coalesce(new.completed_at, now()) > new.due_at,
      delay_seconds = case
        when new.due_at is null then 0
        when new.completed_at is not null then greatest(extract(epoch from (new.completed_at - new.due_at))::bigint, 0)
        else greatest(extract(epoch from (now() - new.due_at))::bigint, 0)
      end,
      approval_status = case when new.task_status = 'completed' then 'approved' else approval_status end
  where task_id = new.id;
  return new;
end;
$$;

drop trigger if exists sync_task_performance_task_trigger on public.event_department_tasks;
create trigger sync_task_performance_task_trigger
after update of task_status, started_at, completed_at, due_at on public.event_department_tasks
for each row execute function public.sync_task_performance_from_task();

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
        from public.event_task_submissions submission
        where submission.task_id = new.task_id
          and submission.submission_status = 'revision_requested'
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

drop trigger if exists sync_task_performance_submission_trigger on public.event_task_submissions;
create trigger sync_task_performance_submission_trigger
after insert or update of submission_status on public.event_task_submissions
for each row execute function public.sync_task_performance_from_submission();

insert into public.task_performance_metrics (
  task_id, event_id, department_id, volunteer_profile_id, assigned_at,
  started_at, first_submitted_at, completed_at, deadline, delay_seconds,
  was_late, revision_count, approval_status, approved_by, reviewed_at
)
select
  task.id, task.event_id, task.department_id, assignee.volunteer_profile_id,
  assignee.assigned_at, task.started_at,
  (select min(submitted_at) from public.event_task_submissions where task_id = task.id),
  task.completed_at, task.due_at,
  case when task.due_at is null or task.completed_at is null then 0 else greatest(extract(epoch from (task.completed_at - task.due_at))::bigint, 0) end,
  task.due_at is not null and coalesce(task.completed_at, now()) > task.due_at,
  (select count(*)::integer from public.event_task_submissions where task_id = task.id and submission_status = 'revision_requested'),
  case
    when task.task_status = 'completed' then 'approved'
    when exists (select 1 from public.event_task_submissions where task_id = task.id and submission_status = 'revision_requested') then 'revision_required'
    when exists (select 1 from public.event_task_submissions where task_id = task.id and submission_status = 'under_review') then 'under_review'
    when exists (select 1 from public.event_task_submissions where task_id = task.id and submission_status = 'submitted') then 'submitted'
    else 'pending'
  end,
  (select reviewed_by from public.event_task_submissions where task_id = task.id and submission_status = 'approved' order by reviewed_at desc limit 1),
  (select reviewed_at from public.event_task_submissions where task_id = task.id and submission_status in ('approved', 'revision_requested') order by reviewed_at desc limit 1)
from public.event_task_assignees assignee
join public.event_department_tasks task on task.id = assignee.task_id
where assignee.assignment_status in ('active', 'completed')
on conflict (task_id, volunteer_profile_id) do nothing;

create or replace function public.refresh_event_checklist_delays()
returns integer
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_item public.event_task_assignments%rowtype;
  v_recipient record;
  v_event_title text;
  v_count integer := 0;
begin
  if public.current_volunteer_profile_id() is null then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  for v_item in
    select *
    from public.event_task_assignments
    where due_at < now()
      and status not in ('approved')
      and (not is_delayed or last_delay_notification_at is null or last_delay_notification_at < now() - interval '24 hours')
    for update skip locked
  loop
    select title into v_event_title from public.events where id = v_item.event_id;
    update public.event_task_assignments
    set is_delayed = true,
        delay_started_at = coalesce(delay_started_at, due_at),
        delay_seconds = greatest(extract(epoch from (now() - due_at))::bigint, 0),
        last_delay_notification_at = now()
    where id = v_item.id;

    for v_recipient in
      select distinct recipient_id
      from (
        select assignee.volunteer_profile_id as recipient_id
        from public.event_task_assignees assignee
        where assignee.task_id = v_item.event_department_task_id and assignee.assignment_status = 'active'
        union
        select membership.volunteer_profile_id
        from public.volunteer_department_memberships membership
        where membership.department_id = v_item.department_id
          and membership.membership_status = 'approved'
          and membership.department_role in ('department_head', 'deputy_head')
      ) recipients
    loop
      perform public.send_notification(
        v_recipient.recipient_id,
        'Checklist task delayed',
        format('%s is past its deadline for %s', v_item.task_title, v_event_title),
        'TASK', 'HIGH', 'event_checklist', v_item.id,
        format('/staff/tasks/%s', v_item.event_department_task_id)
      );
    end loop;

    perform public.write_club_audit_log(
      'event.checklist.task_delayed', 'event_task_assignment', v_item.id, v_item.department_id,
      jsonb_build_object('event_id', v_item.event_id, 'due_at', v_item.due_at)
    );
    v_count := v_count + 1;
  end loop;
  return v_count;
end;
$$;

create or replace function public.list_event_checklist_templates()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare v_result jsonb;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', template.id, 'eventType', template.event_type, 'title', template.title,
    'description', template.description, 'status', template.template_status,
    'taskCount', (select count(*) from public.event_checklist_items item where item.template_id = template.id),
    'updatedAt', template.updated_at
  ) order by template.template_status, template.title), '[]'::jsonb)
  into v_result
  from public.event_checklist_templates template;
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
declare v_template public.event_checklist_templates%rowtype; v_items jsonb;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  select * into v_template from public.event_checklist_templates where id = p_template_id;
  if not found then return null; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', item.id, 'serialNumber', item.serial_number, 'taskTitle', item.task_title,
    'taskDescription', item.task_description, 'departmentId', item.department_id,
    'departmentName', department.name, 'priority', item.priority,
    'defaultDeadlineDays', item.default_deadline_days, 'isRequired', item.is_required
  ) order by item.serial_number), '[]'::jsonb)
  into v_items
  from public.event_checklist_items item
  join public.club_departments department on department.id = item.department_id
  where item.template_id = p_template_id;
  return jsonb_build_object(
    'id', v_template.id, 'eventType', v_template.event_type, 'title', v_template.title,
    'description', v_template.description, 'status', v_template.template_status,
    'sourceTemplateId', v_template.source_template_id, 'items', v_items
  );
end;
$$;

create or replace function public.create_event_checklist_template(
  p_event_type text, p_title text, p_description text default null
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_id uuid;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  insert into public.event_checklist_templates (event_type, title, description, created_by)
  values (
    lower(regexp_replace(btrim(p_event_type), '[^a-zA-Z0-9]+', '_', 'g')),
    btrim(p_title), nullif(btrim(coalesce(p_description, '')), ''), public.current_volunteer_profile_id()
  )
  returning id into v_id;
  perform public.write_club_audit_log('event.checklist.template_create', 'event_checklist_template', v_id, null, '{}'::jsonb);
  return v_id;
end;
$$;

create or replace function public.update_event_checklist_template(
  p_template_id uuid, p_title text, p_description text
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  update public.event_checklist_templates
  set title = btrim(p_title), description = nullif(btrim(coalesce(p_description, '')), '')
  where id = p_template_id;
  if not found then raise exception 'Template not found' using errcode = '02000'; end if;
  perform public.write_club_audit_log('event.checklist.template_update', 'event_checklist_template', p_template_id, null, '{}'::jsonb);
  return p_template_id;
end;
$$;

create or replace function public.duplicate_event_checklist_template(
  p_template_id uuid, p_event_type text, p_title text
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_source public.event_checklist_templates%rowtype; v_new uuid;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  select * into v_source from public.event_checklist_templates where id = p_template_id;
  if not found then raise exception 'Template not found' using errcode = '02000'; end if;
  insert into public.event_checklist_templates (event_type, title, description, created_by, source_template_id)
  values (
    lower(regexp_replace(btrim(p_event_type), '[^a-zA-Z0-9]+', '_', 'g')),
    btrim(p_title), v_source.description, public.current_volunteer_profile_id(), v_source.id
  ) returning id into v_new;
  insert into public.event_checklist_items (
    template_id, task_title, task_description, department_id, priority,
    default_deadline_days, serial_number, is_required
  )
  select v_new, task_title, task_description, department_id, priority,
    default_deadline_days, serial_number, is_required
  from public.event_checklist_items where template_id = v_source.id;
  perform public.write_club_audit_log('event.checklist.template_duplicate', 'event_checklist_template', v_new, null, jsonb_build_object('source_template_id', v_source.id));
  return v_new;
end;
$$;

create or replace function public.archive_event_checklist_template(p_template_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  update public.event_checklist_templates
  set template_status = 'archived', archived_by = public.current_volunteer_profile_id(), archived_at = now()
  where id = p_template_id;
  if not found then raise exception 'Template not found' using errcode = '02000'; end if;
  perform public.write_club_audit_log('event.checklist.template_archive', 'event_checklist_template', p_template_id, null, '{}'::jsonb);
  return p_template_id;
end;
$$;

create or replace function public.add_event_checklist_template_item(
  p_template_id uuid, p_task_title text, p_task_description text, p_department_id uuid,
  p_priority text, p_default_deadline_days integer, p_is_required boolean default true
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_id uuid; v_serial integer;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if p_priority not in ('low', 'normal', 'high', 'urgent') or p_default_deadline_days < 0 then raise exception 'Invalid template task' using errcode = '22023'; end if;
  select coalesce(max(serial_number), 0) + 1 into v_serial from public.event_checklist_items where template_id = p_template_id;
  insert into public.event_checklist_items (
    template_id, task_title, task_description, department_id, priority,
    default_deadline_days, serial_number, is_required
  ) values (
    p_template_id, btrim(p_task_title), nullif(btrim(coalesce(p_task_description, '')), ''),
    p_department_id, p_priority, p_default_deadline_days, v_serial, coalesce(p_is_required, true)
  ) returning id into v_id;
  perform public.write_club_audit_log('event.checklist.template_task_create', 'event_checklist_item', v_id, p_department_id, jsonb_build_object('template_id', p_template_id));
  return v_id;
end;
$$;

create or replace function public.update_event_checklist_template_item(
  p_item_id uuid, p_task_title text, p_task_description text, p_department_id uuid,
  p_priority text, p_default_deadline_days integer, p_is_required boolean
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  if p_priority not in ('low', 'normal', 'high', 'urgent') or p_default_deadline_days < 0 then raise exception 'Invalid template task' using errcode = '22023'; end if;
  update public.event_checklist_items
  set task_title = btrim(p_task_title), task_description = nullif(btrim(coalesce(p_task_description, '')), ''),
      department_id = p_department_id, priority = p_priority,
      default_deadline_days = p_default_deadline_days, is_required = coalesce(p_is_required, true)
  where id = p_item_id;
  if not found then raise exception 'Template task not found' using errcode = '02000'; end if;
  perform public.write_club_audit_log('event.checklist.template_task_update', 'event_checklist_item', p_item_id, p_department_id, '{}'::jsonb);
  return p_item_id;
end;
$$;

create or replace function public.remove_event_checklist_template_item(p_item_id uuid)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_template uuid; v_department uuid;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then raise exception 'Not authorized' using errcode = '42501'; end if;
  select template_id, department_id into v_template, v_department from public.event_checklist_items where id = p_item_id;
  if not found then raise exception 'Template task not found' using errcode = '02000'; end if;
  delete from public.event_checklist_items where id = p_item_id;
  perform public.write_club_audit_log('event.checklist.template_task_remove', 'event_checklist_template', v_template, v_department, jsonb_build_object('item_id', p_item_id));
  return p_item_id;
end;
$$;

create or replace function public.get_event_checklist_progress(p_event_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_result jsonb;
  v_departments jsonb;
  v_instance uuid;
  v_total bigint;
  v_approved bigint;
  v_pending bigint;
  v_delayed bigint;
  v_revision bigint;
begin
  select id into v_instance from public.event_checklist_instances where event_id = p_event_id;
  if v_instance is null then return null; end if;
  if not (
    public.can_manage_event_checklist(p_event_id)
    or public.can_review_event_checklist(p_event_id)
    or public.is_event_checklist_panel_viewer()
    or exists (
      select 1 from public.event_task_assignments item
      where item.checklist_instance_id = v_instance
        and public.is_event_checklist_department_member(item.department_id)
    )
  ) then raise exception 'Not authorized' using errcode = '42501'; end if;

  select
    count(*),
    count(*) filter (where item.status = 'approved'),
    count(*) filter (where item.status in ('pending', 'assigned', 'in_progress', 'submitted', 'under_review')),
    count(*) filter (where item.is_delayed),
    count(*) filter (where item.status = 'revision_required')
  into v_total, v_approved, v_pending, v_delayed, v_revision
  from public.event_task_assignments item
  where item.checklist_instance_id = v_instance
    and (
      public.can_manage_event_checklist(p_event_id)
      or public.can_review_event_checklist(p_event_id)
      or public.is_event_checklist_panel_viewer()
      or public.is_event_checklist_department_member(item.department_id)
    );

  select coalesce(jsonb_agg(jsonb_build_object(
    'departmentId', department_id, 'departmentName', department_name,
    'totalTasks', total_tasks, 'approvedTasks', approved_tasks,
    'pendingTasks', pending_tasks, 'delayedTasks', delayed_tasks,
    'revisionRequiredTasks', revision_tasks, 'progressPercent', progress_percent
  ) order by department_name), '[]'::jsonb)
  into v_departments
  from (
    select item.department_id, department.name as department_name,
      count(*) as total_tasks,
      count(*) filter (where item.status = 'approved') as approved_tasks,
      count(*) filter (where item.status in ('pending', 'assigned', 'in_progress', 'submitted', 'under_review')) as pending_tasks,
      count(*) filter (where item.is_delayed) as delayed_tasks,
      count(*) filter (where item.status = 'revision_required') as revision_tasks,
      case when count(*) = 0 then 0 else round(100.0 * count(*) filter (where item.status = 'approved') / count(*)) end as progress_percent
    from public.event_task_assignments item
    join public.club_departments department on department.id = item.department_id
    where item.checklist_instance_id = v_instance
      and (
        public.can_manage_event_checklist(p_event_id)
        or public.can_review_event_checklist(p_event_id)
        or public.is_event_checklist_panel_viewer()
        or public.is_event_checklist_department_member(item.department_id)
      )
    group by item.department_id, department.name
  ) department_rows;

  v_result := jsonb_build_object(
    'totalTasks', v_total,
    'approvedTasks', v_approved,
    'pendingTasks', v_pending,
    'delayedTasks', v_delayed,
    'revisionRequiredTasks', v_revision,
    'progressPercent', case when v_total = 0 then 0 else round(100.0 * v_approved / v_total) end,
    'departments', v_departments
  );
  return v_result;
end;
$$;
create or replace function public.get_my_event_task_performance()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare v_profile uuid := public.current_volunteer_profile_id(); v_result jsonb;
begin
  if v_profile is null then raise exception 'Not authorized' using errcode = '42501'; end if;
  select jsonb_build_object(
    'assignedTasks', count(*),
    'completedTasks', count(*) filter (where approval_status = 'approved'),
    'lateTasks', count(*) filter (where was_late),
    'revisionRequiredTasks', count(*) filter (where revision_count > 0),
    'averageCompletionSeconds', coalesce(round(avg(extract(epoch from (completed_at - assigned_at))) filter (where completed_at is not null)), 0),
    'approvalRate', case when count(*) = 0 then 0 else round(100.0 * count(*) filter (where approval_status = 'approved') / count(*), 2) end
  ) into v_result
  from public.task_performance_metrics
  where volunteer_profile_id = v_profile;
  return v_result;
end;
$$;

alter table public.event_checklist_task_status_history enable row level security;
alter table public.event_task_updates enable row level security;
alter table public.event_task_update_evidence_links enable row level security;
alter table public.task_performance_metrics enable row level security;

create policy event_task_updates_select_policy
on public.event_task_updates for select to authenticated
using (public.can_view_event_task(task_id));

create policy event_task_update_evidence_select_policy
on public.event_task_update_evidence_links for select to authenticated
using (exists (
  select 1 from public.event_task_updates task_update
  where task_update.id = task_update_id
    and public.can_view_event_task(task_update.task_id)
));

create policy checklist_status_history_select_policy
on public.event_checklist_task_status_history for select to authenticated
using (exists (
  select 1 from public.event_task_assignments assignment
  where assignment.id = event_task_assignment_id
    and (
      public.can_manage_event_checklist(assignment.event_id)
      or public.can_review_event_checklist(assignment.event_id)
      or public.is_event_checklist_panel_viewer()
      or public.is_event_checklist_department_member(assignment.department_id)
    )
));

create policy task_performance_metrics_own_select_policy
on public.task_performance_metrics for select to authenticated
using (
  volunteer_profile_id = public.current_volunteer_profile_id()
  or public.can_manage_event_checklist(event_id)
  or public.can_review_event_checklist(event_id)
);

revoke all on public.event_checklist_task_status_history from anon, authenticated;
revoke all on public.event_task_updates from anon, authenticated;
revoke all on public.event_task_update_evidence_links from anon, authenticated;
revoke all on public.task_performance_metrics from anon, authenticated;
grant select on public.event_checklist_task_status_history to authenticated;
grant select on public.event_task_updates to authenticated;
grant select on public.event_task_update_evidence_links to authenticated;
grant select on public.task_performance_metrics to authenticated;

revoke all on function public.begin_event_task_review(uuid) from public;
revoke all on function public.add_event_task_update(uuid, text, integer, jsonb) from public;
revoke all on function public.refresh_event_checklist_delays() from public;
revoke all on function public.list_event_checklist_templates() from public;
revoke all on function public.get_event_checklist_template(uuid) from public;
revoke all on function public.create_event_checklist_template(text, text, text) from public;
revoke all on function public.update_event_checklist_template(uuid, text, text) from public;
revoke all on function public.duplicate_event_checklist_template(uuid, text, text) from public;
revoke all on function public.archive_event_checklist_template(uuid) from public;
revoke all on function public.add_event_checklist_template_item(uuid, text, text, uuid, text, integer, boolean) from public;
revoke all on function public.update_event_checklist_template_item(uuid, text, text, uuid, text, integer, boolean) from public;
revoke all on function public.remove_event_checklist_template_item(uuid) from public;
revoke all on function public.get_event_checklist_progress(uuid) from public;
revoke all on function public.get_my_event_task_performance() from public;

grant execute on function public.begin_event_task_review(uuid) to authenticated;
grant execute on function public.add_event_task_update(uuid, text, integer, jsonb) to authenticated;
grant execute on function public.refresh_event_checklist_delays() to authenticated;
grant execute on function public.list_event_checklist_templates() to authenticated;
grant execute on function public.get_event_checklist_template(uuid) to authenticated;
grant execute on function public.create_event_checklist_template(text, text, text) to authenticated;
grant execute on function public.update_event_checklist_template(uuid, text, text) to authenticated;
grant execute on function public.duplicate_event_checklist_template(uuid, text, text) to authenticated;
grant execute on function public.archive_event_checklist_template(uuid) to authenticated;
grant execute on function public.add_event_checklist_template_item(uuid, text, text, uuid, text, integer, boolean) to authenticated;
grant execute on function public.update_event_checklist_template_item(uuid, text, text, uuid, text, integer, boolean) to authenticated;
grant execute on function public.remove_event_checklist_template_item(uuid) to authenticated;
grant execute on function public.get_event_checklist_progress(uuid) to authenticated;
grant execute on function public.get_my_event_task_performance() to authenticated;
