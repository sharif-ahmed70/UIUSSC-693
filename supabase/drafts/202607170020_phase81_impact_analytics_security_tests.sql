-- Phase 8.1 rollback-only acceptance test. Development project only.
begin;

create temporary table phase81_context as
select
  creator.id as creator_profile_id,
  creator.auth_user_id as creator_auth_user_id,
  reviewer.id as reviewer_profile_id,
  reviewer.auth_user_id as reviewer_auth_user_id,
  core_position.id as core_position_id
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
) creator
cross join lateral (
  select profile.id, profile.auth_user_id
  from public.volunteer_profiles profile
  where lower(profile.email) = 'test.volunteer.head@uiu.ac.bd'
    and profile.account_status = 'approved' and profile.onboarding_status = 'approved'
    and profile.archived_at is null and profile.auth_user_id is not null
  limit 1
) reviewer
cross join lateral (
  select position.id from public.club_positions position
  where position.is_core_panel = true and position.status = 'active' and position.archived_at is null
  order by position.display_order limit 1
) core_position;

do $$ begin
  if not exists (select 1 from phase81_context) then
    raise exception 'Phase 8.1 test requires an active Core Panel member and the development Volunteer Head account';
  end if;
end $$;

create temporary table phase81_event as
with inserted as (
  insert into public.events (title, slug, summary, description, category, event_date, location, status)
  values ('Phase 8.1 rollback event', 'phase-81-rollback-event-' || replace(gen_random_uuid()::text, '-', ''),
    'Rollback-only impact analytics event.', 'Rollback-only impact analytics acceptance event.',
    'Other', current_date, 'UIU Campus', 'completed')
  returning id
)
select id from inserted;

create temporary table phase81_record(id uuid);
grant select on phase81_context, phase81_event, phase81_record to authenticated;
grant insert on phase81_record to authenticated;
set local role authenticated;

-- A normal department head cannot access impact management.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select reviewer_auth_user_id from phase81_context), 'role', 'authenticated'
)::text, true);
do $$ begin
  if public.can_access_impact('impact.manage', null) then raise exception 'Normal department head received impact.manage'; end if;
  begin
    perform public.save_event_impact_record(
      (select id from phase81_event), 10, 2, 5, 8, 5, 3, 1000, 0,
      'Unauthorized impact summary.', null, null, '{}'::uuid[], '{}'::uuid[]
    );
    raise exception 'Unauthorized impact record creation succeeded';
  exception when sqlstate '42501' then null; end;
end $$;

-- UIU Student has no volunteer profile and cannot access impact management.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', '7cd91402-2c17-42e8-8dda-3e6eec1d9d62', 'role', 'authenticated'
)::text, true);
do $$ begin
  if public.can_access_impact('impact.view', null) then raise exception 'UIU Student received impact.view'; end if;
end $$;

-- Active Core Panel creator can create and submit.
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select creator_auth_user_id from phase81_context), 'role', 'authenticated'
)::text, true);

do $$
declare v_record uuid; v_category uuid;
begin
  select id into v_category from public.get_impact_category_options() limit 1;
  if v_category is null then raise exception 'Impact category seed is required'; end if;
  if not public.can_access_impact('impact.manage', null) then raise exception 'Core Panel member lacks impact.manage'; end if;
  begin
    perform public.save_event_impact_record(
      (select id from phase81_event), 1, 2, 5, 0, 0, 0, 0, 0,
      'Invalid count acceptance test.', null, null, '{}'::uuid[], '{}'::uuid[]
    );
    raise exception 'Participant validation did not run';
  exception when sqlstate '22023' then null; end;

  v_record := public.save_event_impact_record(
    (select id from phase81_event), 120, 25, 80.5, 200, 150, 50, 25000, 10000,
    'UIUSSC delivered measurable community support through a coordinated activity.',
    'Volunteer coordination and beneficiary engagement were successful.',
    'Transport timing required adjustment.',
    array[v_category], '{}'::uuid[]
  );
  insert into phase81_record(id) values (v_record);
  perform public.submit_event_impact_record(v_record);
  perform public.start_impact_verification(v_record);

  begin perform public.verify_event_impact_record(v_record); raise exception 'Self-verification succeeded';
  exception when sqlstate '42501' then null; end;
end $$;

reset role;

-- Grant the existing development reviewer a rollback-only Core Panel assignment.
insert into public.volunteer_club_positions (
  volunteer_profile_id, club_position_id, status, is_primary, term_start, assigned_by, reason
)
select reviewer_profile_id, core_position_id, 'active', false, current_date, creator_profile_id,
  'Phase 8.1 rollback-only impact reviewer fixture'
from phase81_context;

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select reviewer_auth_user_id from phase81_context), 'role', 'authenticated'
)::text, true);

do $$
declare v_record uuid := (select id from phase81_record);
begin
  if not public.can_access_impact('impact.verify', null) then raise exception 'Authorized Core Panel reviewer lacks impact.verify'; end if;
  perform public.verify_event_impact_record(v_record);

  begin
    perform public.save_event_impact_record(
      (select id from phase81_event), 120, 25, 80.5, 200, 150, 50, 25000, 10000,
      'Attempted verified overwrite.', null, null, '{}'::uuid[], '{}'::uuid[]
    );
    raise exception 'Verified record was edited';
  exception when sqlstate '55000' then null; end;

  perform public.publish_event_impact_record(v_record);
  perform public.get_annual_impact_summary(extract(year from current_date)::integer);
  perform public.get_department_impact_contribution(extract(year from current_date)::integer);
end $$;

reset role;
do $$ begin
  if (select count(*) from public.club_audit_logs
      where created_at >= transaction_timestamp()
        and action in ('IMPACT_RECORD_CREATED', 'IMPACT_SUBMITTED', 'IMPACT_VERIFICATION_STARTED', 'IMPACT_VERIFIED', 'IMPACT_PUBLISHED')) <> 5 then
    raise exception 'Expected impact audit events were not recorded';
  end if;
  if (select status from public.event_impact_records where event_id = (select id from phase81_event)) <> 'published' then
    raise exception 'Impact lifecycle did not reach published';
  end if;
end $$;

rollback;





