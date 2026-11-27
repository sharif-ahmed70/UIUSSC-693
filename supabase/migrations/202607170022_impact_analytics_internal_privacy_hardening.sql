-- Strict internal-only privacy boundary for Phase 8 impact analytics.
-- All impact table reads and writes are now available only through permission-gated RPCs.

create or replace function public.get_impact_category_options()
returns table(id uuid, name text)
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
begin
  if not public.can_access_impact('impact.view', null) then
    raise exception 'Not authorized to view impact categories' using errcode = '42501';
  end if;
  return query select category.id, category.name from public.impact_categories category order by category.name;
end;
$$;

create or replace function public.get_impact_management_data()
returns jsonb
language plpgsql
stable
security definer
set search_path = public, auth, pg_temp
as $$
declare v_result jsonb;
begin
  if not public.can_access_impact('impact.view', null) then
    raise exception 'Not authorized to view impact records' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'canManage', public.can_access_impact('impact.manage', null),
    'canVerify', public.can_access_impact('impact.verify', null),
    'events', coalesce((
      select jsonb_agg(jsonb_build_object('id', event.id, 'title', event.title, 'eventDate', event.event_date) order by event.event_date desc, event.title)
      from public.events event where event.status not in ('cancelled', 'archived')
    ), '[]'::jsonb),
    'categories', coalesce((
      select jsonb_agg(jsonb_build_object('id', category.id, 'name', category.name) order by category.name)
      from public.impact_categories category
    ), '[]'::jsonb),
    'sdgs', coalesce((
      select jsonb_agg(jsonb_build_object('id', sdg.id, 'goalNumber', sdg.goal_number, 'name', sdg.name) order by sdg.goal_number)
      from public.sdg_goals sdg
    ), '[]'::jsonb),
    'records', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', record.id, 'eventId', record.event_id, 'eventTitle', event.title, 'eventDate', event.event_date,
        'status', record.status, 'participantCount', record.participant_count,
        'volunteerCount', record.volunteer_count, 'volunteerHours', record.volunteer_hours,
        'beneficiaryCount', record.beneficiary_count, 'directBeneficiaryCount', record.direct_beneficiary_count,
        'indirectBeneficiaryCount', record.indirect_beneficiary_count, 'budgetUsed', record.budget_used,
        'donationAmount', record.donation_amount, 'impactSummary', record.impact_summary,
        'successNotes', record.success_notes, 'challenges', record.challenges,
        'rejectionReason', record.rejection_reason, 'updatedAt', record.updated_at,
        'categoryIds', coalesce((select jsonb_agg(mapping.category_id order by mapping.category_id) from public.event_impact_categories mapping where mapping.event_id = record.event_id), '[]'::jsonb),
        'sdgIds', coalesce((select jsonb_agg(mapping.sdg_id order by mapping.sdg_id) from public.event_sdg_mappings mapping where mapping.event_id = record.event_id), '[]'::jsonb)
      ) order by record.updated_at desc)
      from public.event_impact_records record join public.events event on event.id = record.event_id
      where public.can_access_impact('impact.view', record.event_id)
    ), '[]'::jsonb)
  ) into v_result;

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
declare
  v_log_id uuid;
  v_actor uuid := public.current_volunteer_profile_id();
  v_report_type text;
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

  v_report_type := case p_action
    when 'IMPACT_DASHBOARD_ACCESSED' then 'impact_dashboard'
    when 'IMPACT_ADVISOR_SUMMARY_VIEWED' then 'advisor_impact_summary'
    when 'IMPACT_EVENT_DETAIL_VIEWED' then 'event_impact_detail'
    else coalesce(nullif(btrim(p_metadata->>'report_type'), ''), 'annual_impact_summary')
  end;

  v_log_id := public.write_club_audit_log(
    p_action, 'impact_analytics', null, null,
    jsonb_build_object(
      'year', p_year,
      'format', p_format,
      'report_type', v_report_type,
      'generated_by', v_actor,
      'generated_at', now()
    ) || (coalesce(p_metadata, '{}'::jsonb) - 'generated_by' - 'generated_at')
  );
  return v_log_id;
end;
$$;

-- Defense in depth: PostgREST clients cannot query any impact table directly,
-- even when authenticated. Security-definer RPCs remain the only data boundary.
revoke all on table public.event_impact_records from anon, authenticated, public;
revoke all on table public.impact_categories from anon, authenticated, public;
revoke all on table public.event_impact_categories from anon, authenticated, public;
revoke all on table public.sdg_goals from anon, authenticated, public;
revoke all on table public.event_sdg_mappings from anon, authenticated, public;

revoke all on function public.get_impact_category_options() from anon, public;
revoke all on function public.get_impact_management_data() from anon, public;
revoke all on function public.record_impact_analytics_event(text, integer, text, jsonb) from anon, public;
grant execute on function public.get_impact_category_options() to authenticated;
grant execute on function public.get_impact_management_data() to authenticated;
grant execute on function public.record_impact_analytics_event(text, integer, text, jsonb) to authenticated;
