-- Preserve custom Phase 6.2 importance and weight values when templates are
-- loaded into an event checklist or duplicated.

create or replace function public.sync_checklist_importance_defaults()
returns trigger
language plpgsql
set search_path = public, auth, pg_temp
as $$
begin
  if tg_op = 'INSERT'
     and tg_table_name = 'event_task_assignments'
     and new.checklist_item_id is not null then
    select item.importance_level, item.performance_weight
    into new.importance_level, new.performance_weight
    from public.event_checklist_items item
    where item.id = new.checklist_item_id;
  elsif tg_op = 'INSERT'
     and (new.importance_level, new.performance_weight)
       is distinct from ('medium'::text, 5) then
    -- Explicit Phase 6.2 values were supplied; keep them unchanged.
    null;
  elsif tg_op = 'INSERT'
     or (
       tg_op = 'UPDATE'
       and old.priority is distinct from new.priority
       and old.importance_level = new.importance_level
     ) then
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

create or replace function public.duplicate_event_checklist_template(
  p_template_id uuid,
  p_event_type text,
  p_title text
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_source public.event_checklist_templates%rowtype;
  v_new uuid;
begin
  if not public.has_effective_permission('event.checklist.manage', 'global', null) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  select *
  into v_source
  from public.event_checklist_templates
  where id = p_template_id;
  if not found then
    raise exception 'Template not found' using errcode = '02000';
  end if;

  insert into public.event_checklist_templates (
    event_type, title, description, created_by, source_template_id
  )
  values (
    lower(regexp_replace(btrim(p_event_type), '[^a-zA-Z0-9]+', '_', 'g')),
    btrim(p_title),
    v_source.description,
    public.current_volunteer_profile_id(),
    v_source.id
  )
  returning id into v_new;

  insert into public.event_checklist_items (
    template_id, task_title, task_description, department_id, priority,
    importance_level, performance_weight, default_deadline_days,
    serial_number, is_required
  )
  select
    v_new, task_title, task_description, department_id, priority,
    importance_level, performance_weight, default_deadline_days,
    serial_number, is_required
  from public.event_checklist_items
  where template_id = v_source.id;

  perform public.write_club_audit_log(
    'event.checklist.template_duplicate',
    'event_checklist_template',
    v_new,
    null,
    jsonb_build_object('source_template_id', v_source.id)
  );
  return v_new;
end;
$$;
