-- Phase 8.2 rollback-only authenticated analytics acceptance test. Development project only.
begin;

create temporary table phase82_context as
select creator.id creator_profile_id, creator.auth_user_id creator_auth_user_id
from lateral (
  select profile.id, profile.auth_user_id
  from public.volunteer_profiles profile
  join public.volunteer_club_positions assignment on assignment.volunteer_profile_id = profile.id
  join public.club_positions position on position.id = assignment.club_position_id
  where profile.account_status = 'approved' and profile.onboarding_status = 'approved'
    and profile.archived_at is null and profile.auth_user_id is not null
    and assignment.status = 'active' and position.is_core_panel = true
    and position.status = 'active' and position.archived_at is null
  order by assignment.is_primary desc, assignment.term_start desc limit 1
) creator;

do $$ begin
  if not exists (select 1 from phase82_context) then raise exception 'Phase 8.2 test requires an active Core Panel account'; end if;
end $$;

create temporary table phase82_event as
with inserted as (
  insert into public.events (title, slug, summary, description, category, event_date, start_time, end_time, location, status)
  values (
    'Phase 8.2 rollback event', 'phase-82-rollback-event-' || replace(gen_random_uuid()::text, '-', ''),
    'Rollback-only analytics event.', 'Rollback-only analytics aggregation event.', 'Other',
    make_date(extract(year from current_date)::integer, 3, 15), '10:00', '12:00', 'UIU Campus', 'completed'
  ) returning id, event_date
)
select id, event_date from inserted;

insert into public.event_impact_records (
  event_id, created_by, verified_by, participant_count, volunteer_count, volunteer_hours,
  beneficiary_count, direct_beneficiary_count, indirect_beneficiary_count,
  budget_used, donation_amount, impact_summary, status,
  submitted_by, submitted_at, verified_at, published_by, published_at
)
select event.id, context.creator_profile_id, context.creator_profile_id,
  100, 20, 50, 250, 200, 50, 12000, 5000,
  'Rollback-only verified impact record for dashboard aggregation testing.', 'published',
  context.creator_profile_id, now(), now(), context.creator_profile_id, now()
from phase82_event event cross join phase82_context context;

insert into public.event_impact_categories (event_id, category_id)
select event.id, category.id from phase82_event event cross join lateral (select id from public.impact_categories order by name limit 1) category;
insert into public.event_sdg_mappings (event_id, sdg_id)
select event.id, sdg.id from phase82_event event cross join lateral (select id from public.sdg_goals order by goal_number limit 1) sdg;

grant select on phase82_context, phase82_event to authenticated;
set local role authenticated;

-- UIU Student has no profile and cannot access confidential analytics.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '7cd91402-2c17-42e8-8dda-3e6eec1d9d62', 'role', 'authenticated'
)::text, true);
do $$ begin
  begin perform public.get_impact_dashboard(extract(year from current_date)::integer, null, null, 'trusted'); raise exception 'UIU Student accessed impact dashboard';
  exception when sqlstate '42501' then null; end;
end $$;

-- The development Volunteer Head remains denied without impact.view.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '9690c34b-b637-4d55-8d3e-b669a45f4c85', 'role', 'authenticated'
)::text, true);
do $$ begin
  begin perform public.get_impact_dashboard(extract(year from current_date)::integer, null, null, 'trusted'); raise exception 'Volunteer Head accessed impact dashboard';
  exception when sqlstate '42501' then null; end;
end $$;

reset role;

-- Temporarily classify the UIU Student auth identity as a General Member.
insert into public.volunteer_profiles (
  auth_user_id, full_name, student_id, email, phone, academic_department,
  account_status, onboarding_status, member_category, joined_at, approved_at
)
values (
  '7cd91402-2c17-42e8-8dda-3e6eec1d9d62', 'Phase 8.2 General Member',
  'PHASE82-GM-' || left(replace(gen_random_uuid()::text, '-', ''), 8), 'phase82.general.' || left(replace(gen_random_uuid()::text, '-', ''), 8) || '@uiu.ac.bd',
  '+8801700000099', 'CSE', 'approved', 'approved', 'general_member', now(), now()
);

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '7cd91402-2c17-42e8-8dda-3e6eec1d9d62', 'role', 'authenticated'
)::text, true);
do $$ begin
  begin perform public.get_impact_dashboard(extract(year from current_date)::integer, null, null, 'trusted'); raise exception 'General Member accessed impact dashboard';
  exception when sqlstate '42501' then null; end;
end $$;

-- Core Panel can access filtered dashboard and detail read models.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select creator_auth_user_id from phase82_context), 'role', 'authenticated'
)::text, true);

do $$
declare
  v_year integer := extract(year from current_date)::integer;
  v_event uuid := (select id from phase82_event);
  v_category uuid := (select id from public.get_impact_category_options() limit 1);
  v_data jsonb;
  v_detail jsonb;
begin
  v_data := public.get_impact_dashboard(v_year, 3, v_category, 'published');
  if (v_data #>> '{overview,total_events}')::integer <> 1 then raise exception 'Filtered event total is incorrect'; end if;
  if (v_data #>> '{overview,total_volunteers}')::integer <> 20 then raise exception 'Volunteer total is incorrect'; end if;
  if (v_data #>> '{overview,total_volunteer_hours}')::numeric <> 50 then raise exception 'Volunteer hours are incorrect'; end if;
  if (v_data #>> '{overview,total_beneficiaries}')::integer <> 250 then raise exception 'Beneficiary total is incorrect'; end if;
  if jsonb_array_length(v_data->'events') <> 1 then raise exception 'Event performance filter is incorrect'; end if;
  if jsonb_array_length(v_data->'categorySummary') <> 1 then raise exception 'Category summary is incorrect'; end if;
  if jsonb_array_length(v_data->'sdgSummary') <> 1 then raise exception 'SDG summary is incorrect'; end if;
  if lower(v_data::text) ~ '(student_id|email|kpi|performance_review|final_score|donor)' then
    raise exception 'Confidential or KPI fields leaked into impact dashboard';
  end if;

  v_detail := public.get_impact_event_detail(v_event);
  if v_detail #>> '{event,id}' <> v_event::text then raise exception 'Event detail mismatch'; end if;
  if lower(v_detail::text) ~ '(student_id|email|kpi|performance_review|final_score|donor)' then
    raise exception 'Confidential fields leaked into event impact detail';
  end if;

  perform public.record_impact_analytics_event('IMPACT_DASHBOARD_ACCESSED', v_year, 'screen', jsonb_build_object('test', true));
  perform public.record_impact_analytics_event('IMPACT_REPORT_GENERATED', v_year, 'pdf', jsonb_build_object('test', true));
  perform public.record_impact_analytics_event('IMPACT_EXPORT_CREATED', v_year, 'excel', jsonb_build_object('test', true));
end $$;

reset role;
do $$ begin
  if (select count(*) from public.club_audit_logs where created_at >= transaction_timestamp()
      and action in ('IMPACT_DASHBOARD_ACCESSED', 'IMPACT_REPORT_GENERATED', 'IMPACT_EXPORT_CREATED')) <> 3 then
    raise exception 'Expected impact analytics audit logs were not created';
  end if;
end $$;

rollback;


