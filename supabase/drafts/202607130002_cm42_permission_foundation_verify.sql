-- CM-4.2 structural verification. Read-only after the migration is applied.

do $$
declare
  v_count integer;
  v_definition text;
begin
  select pg_get_functiondef('public.can_manage_club_positions()'::regprocedure)
  into v_definition;

  if v_definition not like '%has_active_platform_role(''super_admin'')%'
    or v_definition not like '%has_effective_permission(''committee.manage_positions'', ''global''%'
    or v_definition like '%club_admin%' then
    raise exception 'can_manage_club_positions does not implement the CM-4.2 capability boundary';
  end if;

  select count(*) into v_count
  from (values
    ('assign_club_position(uuid,uuid,boolean,date,text)'::text),
    ('end_club_position(uuid,date,text)'),
    ('transfer_club_position(uuid,uuid,date,text)'),
    ('restore_club_position(uuid,text)'),
    ('revoke_volunteer_club_position(uuid,text)')
  ) signatures(signature)
  where pg_get_functiondef(to_regprocedure('public.' || signature)) like '%can_manage_club_positions()%'
    and pg_get_functiondef(to_regprocedure('public.' || signature)) not like '%club_admin%';

  if v_count <> 5 then
    raise exception 'Expected five position lifecycle functions to use can_manage_club_positions, found %', v_count;
  end if;

  select pg_get_functiondef('public.is_current_operational_president()'::regprocedure)
  into v_definition;

  if v_definition like '%club_admin%'
    or v_definition not like '%position.slug = ''president''%'
    or v_definition not like '%profile.account_status = ''approved''%'
    or v_definition not like '%profile.onboarding_status = ''approved''%' then
    raise exception 'Operational President still depends on a platform role or lacks active-profile checks';
  end if;

  select pg_get_functiondef('public.setup_staff_access(uuid,text,uuid,text)'::regprocedure)
  into v_definition;

  if v_definition like '%insert into public.volunteer_platform_roles%'
    or v_definition like '%''club_admin''%'
    or v_definition not like '%assign_club_position(%' then
    raise exception 'setup_staff_access does not use position lifecycle without club_admin';
  end if;

  select pg_get_functiondef('public.assign_platform_role(uuid,text,text)'::regprocedure)
  into v_definition;

  if v_definition not like '%p_role = ''club_admin''%'
    or v_definition not like '%club_admin is retired%' then
    raise exception 'assign_platform_role does not reject new club_admin grants';
  end if;

  select count(*) into v_count
  from public.platform_role_permission_policies
  where platform_role = 'club_admin'
    and is_active = true;

  if v_count <> 0 then
    raise exception 'Active club_admin permission policies remain: %', v_count;
  end if;

  select count(*) into v_count
  from public.volunteer_platform_roles
  where role = 'club_admin'
    and status = 'active';

  if v_count <> 0 then
    raise exception 'Active historical club_admin grants remain: %', v_count;
  end if;

  if has_function_privilege('anon', 'public.can_manage_club_positions()', 'EXECUTE') then
    raise exception 'Anon must not execute can_manage_club_positions';
  end if;

  select count(*) into v_count
  from pg_trigger
  where tgrelid = 'public.volunteer_platform_roles'::regclass
    and tgname = 'prevent_new_club_admin_assignment_trigger'
    and not tgisinternal;

  if v_count <> 1 then
    raise exception 'New club_admin assignment trigger is missing';
  end if;

  select count(*) into v_count
  from pg_constraint
  where conrelid = 'public.staff_invitations'::regclass
    and conname = 'staff_invitations_no_new_club_admin_check';

  if v_count <> 1 then
    raise exception 'Staff invitation club_admin guard is missing';
  end if;
end;
$$;

select 'cm42_permission_foundation_verified' as result, now() as verified_at;
