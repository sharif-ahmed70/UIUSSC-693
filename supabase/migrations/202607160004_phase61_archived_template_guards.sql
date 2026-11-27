-- Keep archived checklist templates immutable while preserving historical references.

create or replace function public.guard_archived_checklist_template()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if tg_op = 'DELETE' then
    raise exception 'Checklist templates must be archived, not deleted' using errcode = '55000';
  end if;
  if old.template_status = 'archived' then
    raise exception 'Archived checklist templates are read-only' using errcode = '55000';
  end if;
  return new;
end;
$$;

drop trigger if exists guard_archived_checklist_template_trigger on public.event_checklist_templates;
create trigger guard_archived_checklist_template_trigger
before update or delete on public.event_checklist_templates
for each row execute function public.guard_archived_checklist_template();

create or replace function public.guard_archived_checklist_template_item()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_template_id uuid := case when tg_op = 'DELETE' then old.template_id else new.template_id end;
begin
  if exists (
    select 1
    from public.event_checklist_templates template
    where template.id = v_template_id
      and template.template_status = 'archived'
  ) then
    raise exception 'Archived checklist template tasks are read-only' using errcode = '55000';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists guard_archived_checklist_template_item_trigger on public.event_checklist_items;
create trigger guard_archived_checklist_template_item_trigger
before insert or update or delete on public.event_checklist_items
for each row execute function public.guard_archived_checklist_template_item();
