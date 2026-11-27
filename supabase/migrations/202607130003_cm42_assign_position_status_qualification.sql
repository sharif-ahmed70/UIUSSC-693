-- Qualify club position columns that share names with RPC output columns.

create or replace function public.assign_club_position(
  p_profile_id uuid,
  p_position_id uuid,
  p_is_primary boolean default true,
  p_term_start date default current_date,
  p_reason text default null
)
returns table(assignment_id uuid, status text)
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor uuid := public.current_volunteer_profile_id();
  v_assignment public.volunteer_club_positions%rowtype;
  v_new_position public.club_positions%rowtype;
  v_closed_count integer := 0;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
begin
  if v_actor is null or not public.can_manage_club_positions() then
    raise exception 'Not authorized' using errcode = '42501';
  end if;

  if p_profile_id = v_actor then
    raise exception 'Self position assignment is not allowed' using errcode = '42501';
  end if;

  if not exists (
    select 1
    from public.volunteer_profiles profile
    where profile.id = p_profile_id
      and profile.account_status = 'approved'
      and profile.onboarding_status = 'approved'
      and profile.archived_at is null
  ) then
    raise exception 'Target profile must be approved' using errcode = '22023';
  end if;

  select position.* into v_new_position
  from public.club_positions position
  where position.id = p_position_id
    and position.status = 'active'
    and position.archived_at is null
  for update;

  if not found then
    raise exception 'Position must be active' using errcode = '22023';
  end if;

  if v_new_position.is_core_panel then
    update public.volunteer_club_positions assignment
    set status = 'ended',
        is_primary = false,
        term_end = coalesce(p_term_start, current_date),
        ended_by = v_actor,
        ended_at = now(),
        reason = coalesce(v_reason, 'Ended automatically before assigning a new core position')
    from public.club_positions position
    where position.id = assignment.club_position_id
      and position.is_core_panel = true
      and assignment.volunteer_profile_id = p_profile_id
      and assignment.status = 'active'
      and assignment.club_position_id <> p_position_id;

    get diagnostics v_closed_count = row_count;
  end if;

  insert into public.volunteer_club_positions (
    volunteer_profile_id,
    club_position_id,
    status,
    is_primary,
    term_start,
    assigned_by,
    reason
  )
  values (
    p_profile_id,
    p_position_id,
    'active',
    coalesce(p_is_primary, true),
    coalesce(p_term_start, current_date),
    v_actor,
    v_reason
  )
  returning * into v_assignment;

  perform public.write_club_audit_log(
    'POSITION_ASSIGNED',
    'volunteer_profile',
    p_profile_id,
    null,
    jsonb_build_object(
      'assignment_id', v_assignment.id,
      'target_volunteer', p_profile_id,
      'new_position', p_position_id,
      'closed_previous_core_positions', v_closed_count,
      'reason', v_reason
    )
  );

  return query select v_assignment.id, v_assignment.status;
end;
$$;
