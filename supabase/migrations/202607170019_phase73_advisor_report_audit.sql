-- Audited generation event for aggregate advisor reports.

create or replace function public.record_advisor_performance_report_generation(p_year integer, p_format text)
returns uuid
language plpgsql security definer
set search_path = public, auth, pg_temp
as $$
declare v_actor uuid := public.current_volunteer_profile_id();
begin
  if v_actor is null or not public.can_access_performance('performance.view') then
    raise exception 'Not authorized to generate advisor performance reports' using errcode = '42501';
  end if;
  if p_year not between 2000 and 2200 or p_format not in ('pdf', 'excel') then
    raise exception 'Valid report year and format are required' using errcode = '22023';
  end if;
  return public.write_club_audit_log('ADVISOR_PERFORMANCE_REPORT_GENERATED', 'performance', null, null,
    jsonb_build_object('year', p_year, 'format', p_format, 'member_level_data_included', false));
end;
$$;

revoke all on function public.record_advisor_performance_report_generation(integer, text) from anon, public;
grant execute on function public.record_advisor_performance_report_generation(integer, text) to authenticated;
