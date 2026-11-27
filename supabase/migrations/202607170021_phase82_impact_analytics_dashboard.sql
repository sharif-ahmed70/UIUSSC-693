-- Phase 8.2: Core Panel impact analytics dashboard read models.
-- Phase 8.1 impact records and existing operational systems remain authoritative.

create index if not exists events_impact_period_idx
on public.events (event_date desc, id);

create index if not exists event_impact_records_event_status_idx
on public.event_impact_records (event_id, status);

create or replace function public.get_impact_dashboard(
  p_year integer,
  p_month integer default null,
  p_category_id uuid default null,
  p_status text default 'trusted'
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_result jsonb;
  v_status text := lower(btrim(coalesce(p_status, 'trusted')));
begin
  if not public.can_access_impact('impact.view', null) then
    raise exception 'Not authorized to view impact analytics' using errcode = '42501';
  end if;
  if p_year < 2000 or p_year > 2200 then
    raise exception 'Impact year is invalid' using errcode = '22023';
  end if;
  if p_month is not null and p_month not between 1 and 12 then
    raise exception 'Impact month is invalid' using errcode = '22023';
  end if;
  if v_status not in ('all', 'trusted', 'draft', 'submitted', 'verified', 'published') then
    raise exception 'Impact status filter is invalid' using errcode = '22023';
  end if;
  if p_category_id is not null and not exists (select 1 from public.impact_categories where id = p_category_id) then
    raise exception 'Impact category filter is invalid' using errcode = '22023';
  end if;

  with filtered_records as (
    select record.*, event.title event_title, event.event_date, event.location, event.status event_status
    from public.event_impact_records record
    join public.events event on event.id = record.event_id
    where extract(year from event.event_date)::integer = p_year
      and (p_month is null or extract(month from event.event_date)::integer = p_month)
      and (
        v_status = 'all'
        or (v_status = 'trusted' and record.status in ('verified', 'published'))
        or record.status = v_status
      )
      and (
        p_category_id is null
        or exists (
          select 1 from public.event_impact_categories mapping
          where mapping.event_id = record.event_id and mapping.category_id = p_category_id
        )
      )
      and public.can_access_impact('impact.view', record.event_id)
  ), operational_volunteers as (
    select attendance_event.event_id, attendance.volunteer_profile_id
    from public.volunteer_attendance_records attendance
    join public.volunteer_department_attendance_events attendance_event on attendance_event.id = attendance.attendance_event_id
    join filtered_records record on record.event_id = attendance_event.event_id
    where attendance.attendance_status = 'present'
    union
    select assignment.event_id, assignment.volunteer_profile_id
    from public.event_volunteer_assignments assignment
    join filtered_records record on record.event_id = assignment.event_id
    where assignment.status <> 'cancelled'
    union
    select task.event_id, assignee.volunteer_profile_id
    from public.event_task_assignees assignee
    join public.event_department_tasks task on task.id = assignee.task_id
    join filtered_records record on record.event_id = task.event_id
    where assignee.assignment_status <> 'revoked'
  ), overview as (
    select
      count(distinct record.event_id) total_events,
      coalesce(sum(record.volunteer_count), 0)::bigint total_volunteers,
      round(coalesce(sum(record.volunteer_hours), 0)::numeric, 2) total_volunteer_hours,
      coalesce(sum(record.beneficiary_count), 0)::bigint total_beneficiaries,
      count(*) total_impact_records,
      count(*) filter (where record.status = 'published') published_activities
    from filtered_records record
  ), months as (
    select month_number from generate_series(1, 12) month_number
  ), monthly as (
    select month.month_number,
      count(distinct record.event_id) events_conducted,
      coalesce(sum(record.volunteer_count), 0)::bigint volunteer_participation,
      coalesce(sum(record.beneficiary_count), 0)::bigint beneficiary_count,
      round(coalesce(sum(record.volunteer_hours), 0)::numeric, 2) volunteer_hours
    from months month
    left join filtered_records record on extract(month from record.event_date)::integer = month.month_number
    group by month.month_number order by month.month_number
  ), event_rows as (
    select record.*,
      coalesce((
        select jsonb_agg(jsonb_build_object('id', category.id, 'name', category.name) order by category.name)
        from public.event_impact_categories mapping
        join public.impact_categories category on category.id = mapping.category_id
        where mapping.event_id = record.event_id
      ), '[]'::jsonb) categories
    from filtered_records record
  ), category_summary as (
    select category.id, category.name, count(distinct record.event_id) event_count,
      coalesce(sum(record.beneficiary_count), 0)::bigint beneficiary_count,
      round(coalesce(sum(record.volunteer_hours), 0)::numeric, 2) volunteer_hours
    from public.impact_categories category
    join public.event_impact_categories mapping on mapping.category_id = category.id
    join filtered_records record on record.event_id = mapping.event_id
    group by category.id, category.name
  ), sdg_summary as (
    select sdg.id, sdg.goal_number, sdg.name, count(distinct record.event_id) event_count,
      coalesce(sum(record.beneficiary_count), 0)::bigint beneficiary_count,
      round(coalesce(sum(record.volunteer_hours), 0)::numeric, 2) volunteer_hours
    from public.sdg_goals sdg
    join public.event_sdg_mappings mapping on mapping.sdg_id = sdg.id
    join filtered_records record on record.event_id = mapping.event_id
    group by sdg.id, sdg.goal_number, sdg.name
  ), department_summary as (
    select contribution.department_id, contribution.department_name,
      count(distinct contribution.event_id) events_supported,
      round(coalesce(sum(contribution.volunteer_hours), 0)::numeric, 2) volunteer_hours,
      coalesce(sum(contribution.completed_tasks), 0)::bigint completed_tasks
    from public.get_event_volunteer_contribution(null) contribution
    join filtered_records record on record.event_id = contribution.event_id
    group by contribution.department_id, contribution.department_name
  ), calculated_contribution as (
    select
      (select count(distinct volunteer_profile_id) from operational_volunteers) active_volunteers,
      coalesce((select sum(volunteer_hours) from department_summary), 0)::numeric total_calculated_hours
  ), available_years as (
    select distinct extract(year from event.event_date)::integer reporting_year
    from public.event_impact_records record join public.events event on event.id = record.event_id
    where public.can_access_impact('impact.view', record.event_id)
    order by reporting_year desc
  )
  select jsonb_build_object(
    'filters', jsonb_build_object('year', p_year, 'month', p_month, 'categoryId', p_category_id, 'status', v_status),
    'overview', (select to_jsonb(overview) from overview),
    'monthlyTrend', coalesce((select jsonb_agg(to_jsonb(monthly) order by month_number) from monthly), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object(
      'eventId', event_id, 'eventName', event_title, 'eventDate', event_date, 'location', location,
      'status', status, 'volunteers', volunteer_count, 'volunteerHours', volunteer_hours,
      'beneficiaries', beneficiary_count, 'budgetUsed', budget_used, 'categories', categories
    ) order by event_date desc, event_title) from event_rows), '[]'::jsonb),
    'categorySummary', coalesce((select jsonb_agg(jsonb_build_object(
      'categoryId', id, 'categoryName', name, 'eventCount', event_count,
      'beneficiaryCount', beneficiary_count, 'volunteerHours', volunteer_hours
    ) order by event_count desc, name) from category_summary), '[]'::jsonb),
    'sdgSummary', coalesce((select jsonb_agg(jsonb_build_object(
      'sdgId', id, 'goalNumber', goal_number, 'name', name, 'eventCount', event_count,
      'beneficiaryCount', beneficiary_count, 'volunteerHours', volunteer_hours
    ) order by goal_number) from sdg_summary), '[]'::jsonb),
    'departmentContribution', coalesce((select jsonb_agg(jsonb_build_object(
      'departmentId', department_id, 'departmentName', department_name,
      'eventsSupported', events_supported, 'volunteerHours', volunteer_hours,
      'completedTasks', completed_tasks
    ) order by volunteer_hours desc, department_name) from department_summary), '[]'::jsonb),
    'volunteerContribution', (select jsonb_build_object(
      'activeVolunteers', active_volunteers,
      'calculatedVolunteerHours', round(total_calculated_hours, 2),
      'averageHoursPerVolunteer', case when active_volunteers > 0 then round(total_calculated_hours / active_volunteers, 2) else 0 end
    ) from calculated_contribution),
    'availableYears', coalesce((select jsonb_agg(reporting_year order by reporting_year desc) from available_years), '[]'::jsonb)
  ) into v_result;

  return v_result;
end;
$$;

create or replace function public.get_impact_event_detail(p_event_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare v_result jsonb;
begin
  if not public.can_access_impact('impact.view', p_event_id) then
    raise exception 'Not authorized to view event impact' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'event', jsonb_build_object('id', event.id, 'name', event.title, 'date', event.event_date, 'location', event.location, 'eventStatus', event.status),
    'impact', jsonb_build_object(
      'id', record.id, 'status', record.status, 'volunteers', record.volunteer_count,
      'volunteerHours', record.volunteer_hours, 'participants', record.participant_count,
      'beneficiaries', record.beneficiary_count, 'directBeneficiaries', record.direct_beneficiary_count,
      'indirectBeneficiaries', record.indirect_beneficiary_count, 'budgetUsed', record.budget_used,
      'donationAmount', record.donation_amount, 'summary', record.impact_summary,
      'successNotes', record.success_notes, 'challenges', record.challenges,
      'verifiedAt', record.verified_at, 'publishedAt', record.published_at, 'updatedAt', record.updated_at
    ),
    'categories', coalesce((select jsonb_agg(jsonb_build_object('id', category.id, 'name', category.name) order by category.name)
      from public.event_impact_categories mapping join public.impact_categories category on category.id = mapping.category_id
      where mapping.event_id = event.id), '[]'::jsonb),
    'sdgs', coalesce((select jsonb_agg(jsonb_build_object('id', sdg.id, 'goalNumber', sdg.goal_number, 'name', sdg.name) order by sdg.goal_number)
      from public.event_sdg_mappings mapping join public.sdg_goals sdg on sdg.id = mapping.sdg_id
      where mapping.event_id = event.id), '[]'::jsonb),
    'departmentContribution', coalesce((select jsonb_agg(jsonb_build_object(
      'departmentId', contribution.department_id, 'departmentName', contribution.department_name,
      'volunteerCount', contribution.volunteer_count, 'attendanceHours', contribution.attendance_hours,
      'dutyHours', contribution.duty_hours, 'volunteerHours', contribution.volunteer_hours,
      'completedTasks', contribution.completed_tasks
    ) order by contribution.department_name) from public.get_event_volunteer_contribution(event.id) contribution), '[]'::jsonb)
  ) into v_result
  from public.events event
  join public.event_impact_records record on record.event_id = event.id
  where event.id = p_event_id;

  return v_result;
end;
$$;

create or replace function public.record_impact_analytics_event(
  p_action text,
  p_year integer,
  p_format text default null,
  p_metadata jsonb default '{}'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare v_log_id uuid;
begin
  if not public.can_access_impact('impact.view', null) then
    raise exception 'Not authorized to access impact analytics' using errcode = '42501';
  end if;
  if p_action not in ('IMPACT_DASHBOARD_ACCESSED', 'IMPACT_ADVISOR_SUMMARY_VIEWED', 'IMPACT_REPORT_GENERATED', 'IMPACT_EXPORT_CREATED', 'IMPACT_EVENT_DETAIL_VIEWED') then
    raise exception 'Unsupported impact analytics audit action' using errcode = '22023';
  end if;
  if p_format is not null and p_format not in ('pdf', 'excel', 'screen') then
    raise exception 'Unsupported report format' using errcode = '22023';
  end if;
  v_log_id := public.write_club_audit_log(
    p_action, 'impact_analytics', null, null,
    jsonb_build_object('year', p_year, 'format', p_format) || coalesce(p_metadata, '{}'::jsonb)
  );
  return v_log_id;
end;
$$;

revoke all on function public.get_impact_dashboard(integer, integer, uuid, text) from anon, public;
revoke all on function public.get_impact_event_detail(uuid) from anon, public;
revoke all on function public.record_impact_analytics_event(text, integer, text, jsonb) from anon, public;
grant execute on function public.get_impact_dashboard(integer, integer, uuid, text) to authenticated;
grant execute on function public.get_impact_event_detail(uuid) to authenticated;
grant execute on function public.record_impact_analytics_event(text, integer, text, jsonb) to authenticated;


