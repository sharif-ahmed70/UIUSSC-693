-- Retire active club_admin grants while preserving every row for audit history.

do $$
declare
  v_revoked_count integer;
begin
  update public.volunteer_platform_roles
  set status = 'revoked',
      revoked_at = coalesce(revoked_at, now()),
      revocation_reason = coalesce(
        nullif(btrim(revocation_reason), ''),
        'Retired by CM-4.2; operational access now comes from positions and department memberships'
      )
  where role = 'club_admin'
    and status = 'active';

  get diagnostics v_revoked_count = row_count;

  perform public.write_club_audit_log(
    'access_governance.cm42_active_club_admin_revoked',
    'platform_role',
    null,
    null,
    jsonb_build_object(
      'phase', 'CM-4.2',
      'revoked_count', v_revoked_count,
      'historical_rows_preserved', true
    )
  );
end;
$$;
