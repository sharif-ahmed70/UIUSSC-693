-- Phase 3A: read-only effective capability enumeration for account routing.
-- Authorization decisions remain delegated to has_effective_permission().

create or replace function public.get_current_effective_capabilities()
returns table(
  permission_key text,
  scope_type text,
  scope_id uuid
)
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  with current_profile as (
    select public.current_volunteer_profile_id() as profile_id
  ),
  active_permissions as (
    select permission.permission_key
    from public.system_permissions permission
    where permission.is_active = true
  ),
  approved_departments as (
    select distinct membership.department_id
    from public.volunteer_department_memberships membership
    join current_profile profile on profile.profile_id = membership.volunteer_profile_id
    where membership.membership_status = 'approved'
      and membership.removed_at is null
  )
  select
    permission.permission_key,
    'global'::text,
    null::uuid
  from active_permissions permission
  where public.has_effective_permission(permission.permission_key, 'global', null)

  union all

  select
    permission.permission_key,
    'department'::text,
    department.department_id
  from active_permissions permission
  cross join approved_departments department
  where public.has_effective_permission(
    permission.permission_key,
    'department',
    department.department_id
  );
$$;

revoke all on function public.get_current_effective_capabilities() from anon, public;
grant execute on function public.get_current_effective_capabilities() to authenticated;

select public.write_club_audit_log(
  'account_state.capability_resolver_ready',
  'system_permission',
  null,
  null,
  jsonb_build_object('phase', '3A', 'authorization_authority', 'has_effective_permission')
);
