-- Preserve revision/rejection counts even after a submission is superseded.

create or replace function public.sync_task_performance_from_submission()
returns trigger
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_revision_count integer;
begin
  select count(*)::integer
  into v_revision_count
  from public.event_task_submission_history history
  where history.task_id = new.task_id
    and history.new_status = 'revision_requested';

  update public.task_performance_metrics
  set first_submitted_at = coalesce(first_submitted_at, new.submitted_at),
      revision_count = v_revision_count,
      rejected_count = v_revision_count,
      approval_status = case new.submission_status
        when 'submitted' then 'submitted'
        when 'under_review' then 'under_review'
        when 'revision_requested' then 'revision_required'
        when 'approved' then 'approved'
        else approval_status
      end,
      approved_by = case when new.submission_status = 'approved' then new.reviewed_by else approved_by end,
      reviewed_at = case when new.submission_status in ('approved', 'revision_requested') then new.reviewed_at else reviewed_at end
  where task_id = new.task_id;
  return new;
end;
$$;

update public.task_performance_metrics metric
set revision_count = revision.total,
    rejected_count = revision.total
from (
  select history.task_id, count(*)::integer as total
  from public.event_task_submission_history history
  where history.new_status = 'revision_requested'
  group by history.task_id
) revision
where metric.task_id = revision.task_id;
