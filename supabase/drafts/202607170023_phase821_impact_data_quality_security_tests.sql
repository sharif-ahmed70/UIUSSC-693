-- Phase 8.2.1 rollback-only governance acceptance test. Development project only.
begin;

create temporary table phase821_context as
select
  creator.id creator_profile_id,
  creator.auth_user_id creator_auth_user_id,
  reviewer.id reviewer_profile_id,
  reviewer.auth_user_id reviewer_auth_user_id,
  core_position.id core_position_id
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
  if not exists (select 1 from phase821_context) then
    raise exception 'Phase 8.2.1 test requires an active Core Panel member and development Volunteer Head';
  end if;
end $$;

create temporary table phase821_event as
with inserted as (
  insert into public.events (title, slug, summary, description, category, event_date, location, status)
  values ('Phase 8.2.1 governance event', 'phase-821-' || replace(gen_random_uuid()::text, '-', ''),
    'Rollback-only impact governance event.', 'Rollback-only impact governance acceptance event.',
    'Other', '2199-01-15'::date, 'UIU Campus', 'completed') returning id
) select id from inserted;

create temporary table phase821_record(id uuid);
create temporary table phase821_correction(id uuid);
grant select on phase821_context, phase821_event, phase821_record, phase821_correction to authenticated;
grant insert on phase821_record, phase821_correction to authenticated;
grant delete on phase821_correction to authenticated;

-- RPC-only tables remain unavailable even to authenticated clients.
do $$ begin
  if has_table_privilege('authenticated', 'public.event_impact_records', 'select')
    or has_table_privilege('authenticated', 'public.impact_correction_requests', 'select')
    or has_table_privilege('authenticated', 'public.impact_reporting_periods', 'select') then
    raise exception 'Authenticated direct impact table access was restored';
  end if;
end $$;

set local role anon;
do $$ begin
  begin perform public.get_impact_quality_dashboard(2199); raise exception 'Anonymous quality access succeeded';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select reviewer_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);
do $$ begin
  begin perform public.get_impact_quality_dashboard(2199); raise exception 'Unauthorized staff quality access succeeded';
  exception when sqlstate '42501' then null; end;
end $$;

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select creator_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);

do $$
declare v_record uuid; v_category uuid;
begin
  select id into v_category from public.get_impact_category_options() limit 1;
  if v_category is null then raise exception 'Impact category seed is required'; end if;
  v_record := public.save_event_impact_record(
    (select id from phase821_event), 120, 25, 80.5, 200, 150, 50, 25000, 10000,
    'UIUSSC delivered measurable community support through a coordinated activity.',
    'Volunteer coordination was successful.', 'Transport timing required adjustment.',
    array[v_category], '{}'::uuid[]
  );
  insert into phase821_record values (v_record);
  if not ((public.get_impact_completeness(v_record)->>'requiredComplete')::boolean) then
    raise exception 'Complete impact record was marked incomplete';
  end if;
  perform public.submit_event_impact_record(v_record);
  begin perform public.verify_event_impact_record(v_record); raise exception 'Review-stage requirement was bypassed';
  exception when sqlstate '55000' or sqlstate '42501' then null; end;
  perform public.start_impact_verification(v_record);
  begin perform public.verify_event_impact_record(v_record); raise exception 'Self verification succeeded';
  exception when sqlstate '42501' then null; end;
end $$;

reset role;
insert into public.volunteer_club_positions (
  volunteer_profile_id, club_position_id, status, is_primary, term_start, assigned_by, reason
)
select reviewer_profile_id, core_position_id, 'active', false, current_date, creator_profile_id,
  'Phase 8.2.1 rollback-only independent reviewer fixture'
from phase821_context;

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select reviewer_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);
do $$ begin
  perform public.verify_event_impact_record((select id from phase821_record));
  perform public.publish_event_impact_record((select id from phase821_record));
end $$;

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select creator_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);
do $$ declare v_request uuid;
begin
  v_request := public.create_impact_correction_request(
    (select id from phase821_record), 'Correct beneficiary total after evidence reconciliation.',
    jsonb_build_object('beneficiary_count', 210, 'direct_beneficiary_count', 155, 'indirect_beneficiary_count', 55)
  );
  insert into phase821_correction values (v_request);
  begin perform public.review_impact_correction_request(v_request, 'approved', 'Self approval attempt'); raise exception 'Self correction approval succeeded';
  exception when sqlstate '42501' then null; end;
end $$;

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select reviewer_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);
do $$ begin
  perform public.review_impact_correction_request((select id from phase821_correction), 'approved', 'Evidence supports the corrected totals.');
  perform public.transition_impact_reporting_period(2199, 'reviewed', 'Annual impact records are complete and reviewed.');
  perform public.transition_impact_reporting_period(2199, 'finalized', 'Annual impact reporting is approved and frozen.');
end $$;

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select creator_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);
do $$ declare v_request uuid;
begin
  begin
    perform public.save_event_impact_record(
      (select id from phase821_event), 121, 25, 80.5, 210, 155, 55, 25000, 10000,
      'Attempted normal update after annual finalization.', null, null, '{}'::uuid[], '{}'::uuid[]
    );
    raise exception 'Finalized impact record was modified normally';
  exception when sqlstate '55000' then null; end;
  v_request := public.create_impact_correction_request(
    (select id from phase821_record), 'Post-finalization correction supported by final evidence.',
    jsonb_build_object('beneficiary_count', 211, 'direct_beneficiary_count', 156, 'indirect_beneficiary_count', 55)
  );
  delete from phase821_correction;
  insert into phase821_correction values (v_request);
end $$;

select set_config('request.jwt.claims', jsonb_build_object(
  'sub', (select reviewer_auth_user_id from phase821_context), 'role', 'authenticated'
)::text, true);
do $$ begin
  perform public.review_impact_correction_request((select id from phase821_correction), 'approved', 'Final evidence supports this audited correction.');
end $$;

reset role;
do $$ begin
  if (select status from public.impact_reporting_periods where reporting_year = 2199) <> 'finalized' then
    raise exception 'Reporting period did not finalize';
  end if;
  if (select beneficiary_count from public.event_impact_records where id = (select id from phase821_record)) <> 211 then
    raise exception 'Finalized-period approved correction was not applied';
  end if;
  if not exists (select 1 from public.club_audit_logs where created_at >= transaction_timestamp() and action = 'IMPACT_VERIFICATION_STARTED')
    or not exists (select 1 from public.club_audit_logs where created_at >= transaction_timestamp() and action = 'IMPACT_CORRECTION_REQUESTED')
    or not exists (select 1 from public.club_audit_logs where created_at >= transaction_timestamp() and action = 'IMPACT_CORRECTION_APPROVED')
    or not exists (select 1 from public.club_audit_logs where created_at >= transaction_timestamp() and action = 'IMPACT_FINALIZED') then
    raise exception 'Required Phase 8.2.1 audit events are missing';
  end if;
end $$;

rollback;




