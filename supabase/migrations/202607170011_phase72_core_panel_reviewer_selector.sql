-- Server-authoritative reviewer selector for improvement plans.

create or replace function public.get_performance_reviewers()
returns table(profile_id uuid, full_name text, position_name text)
language sql stable security definer
set search_path = public, auth, pg_temp
as $$
  select distinct on (profile.id)
    profile.id,
    profile.full_name,
    position.name
  from public.volunteer_profiles profile
  join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
  join public.club_positions position on position.id = assignment.club_position_id
  where public.can_access_performance('performance.view')
    and profile.account_status = 'approved'
    and profile.onboarding_status = 'approved'
    and profile.archived_at is null
    and assignment.status = 'active'
    and assignment.term_start <= current_date
    and (assignment.term_end is null or assignment.term_end >= current_date)
    and position.is_core_panel = true
    and position.status = 'active'
    and position.archived_at is null
  order by profile.id, assignment.is_primary desc, assignment.term_start desc
$$;

revoke all on function public.get_performance_reviewers() from anon, public;
grant execute on function public.get_performance_reviewers() to authenticated;
