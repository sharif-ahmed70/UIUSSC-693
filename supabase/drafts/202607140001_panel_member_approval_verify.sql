-- Phase 2B structural verification. Read-only after migration deployment.

do $$
declare
  v_count integer;
  v_definition text;
begin
  select count(*) into v_count
  from information_schema.columns
  where table_schema = 'public'
    and table_name = 'club_positions'
    and column_name in (
      'panel_registration_enabled',
      'registration_department_id',
      'registration_department_role'
    );

  if v_count <> 3 then
    raise exception 'Panel registration metadata is incomplete';
  end if;

  select count(*) into v_count
  from public.club_positions position
  where position.panel_registration_enabled = true
    and position.status = 'active'
    and position.archived_at is null;

  if v_count < 20 then
    raise exception 'Expected official Panel Member positions, found %', v_count;
  end if;

  select pg_get_functiondef('public.can_review_panel_approvals()'::regprocedure)
  into v_definition;

  if v_definition not like '%has_active_platform_role(''super_admin'')%'
    or v_definition not like '%is_current_operational_president()%'
    or v_definition not like '%has_effective_permission(''user.approve'', ''global''%'
    or v_definition like '%club_admin%' then
    raise exception 'Panel approval authority is not restricted to Super Admin or an authorized President';
  end if;

  select pg_get_functiondef('public.review_panel_member_registration(uuid,text,text)'::regprocedure)
  into v_definition;

  if v_definition not like '%assign_club_position(%'
    or v_definition not like '%PANEL_MEMBER_APPROVED%'
    or v_definition not like '%send_notification(%'
    or v_definition like '%volunteer_platform_roles%'
    or v_definition like '%permission_policies%' then
    raise exception 'Panel approval transaction bypasses required lifecycle or grants access directly';
  end if;

  select pg_get_functiondef('public.review_membership_application(uuid,text,text,text)'::regprocedure)
  into v_definition;

  if v_definition not like '%Panel Member requests require the Panel Approval workflow%' then
    raise exception 'Legacy membership review can still process Panel Member requests';
  end if;

  if has_function_privilege('anon', 'public.can_review_panel_approvals()', 'EXECUTE')
    or has_function_privilege('anon', 'public.list_panel_approval_requests(text)', 'EXECUTE')
    or has_function_privilege('anon', 'public.review_panel_member_registration(uuid,text,text)', 'EXECUTE') then
    raise exception 'Anon can execute a Panel Approval function';
  end if;

  select count(*) into v_count
  from pg_trigger
  where tgrelid = 'public.membership_applications'::regclass
    and tgname = 'enforce_panel_registration_request_trigger'
    and not tgisinternal;

  if v_count <> 1 then
    raise exception 'Panel position and department request guard is missing';
  end if;
end;
$$;

select 'phase2b_panel_approval_structure_verified' as result, now() as verified_at;
