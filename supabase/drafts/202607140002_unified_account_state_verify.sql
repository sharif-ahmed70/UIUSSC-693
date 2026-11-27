do $$
declare
  v_definition text;
begin
  select pg_get_functiondef('public.get_current_effective_capabilities()'::regprocedure)
  into v_definition;

  if position('has_effective_permission' in v_definition) = 0 then
    raise exception 'Capability enumeration must delegate to has_effective_permission()';
  end if;

  if has_function_privilege('anon', 'public.get_current_effective_capabilities()', 'EXECUTE') then
    raise exception 'Anonymous users must not execute the account capability resolver';
  end if;

  if not has_function_privilege('authenticated', 'public.get_current_effective_capabilities()', 'EXECUTE') then
    raise exception 'Authenticated users require account capability resolver access';
  end if;
end;
$$;

select 'phase3a_account_state_capability_resolver_verified' as result;
