-- Explicit execution boundary for the Phase 7.2 dashboard read model.

revoke all on function public.get_performance_dashboard(uuid, uuid) from anon, public;
grant execute on function public.get_performance_dashboard(uuid, uuid) to authenticated;
