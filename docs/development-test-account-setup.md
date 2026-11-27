# Development Test Account Setup

Use `scripts/setup-development-test-accounts.mjs` as the development-only entry point. It wraps the low-level provisioning worker, reconciles Supabase Auth's canonical phone representation for the marked test registrations, and performs Panel Member approval through the existing lifecycle RPC using the linked development project's active Super Admin actor.

Required process-only environment variables:

- `UIUSSC_ENABLE_DEV_TEST_ACCOUNTS=true`
- `UIUSSC_ENVIRONMENT=development`
- `SUPABASE_PROJECT_REF` matching the configured development URL
- `SUPABASE_SERVICE_ROLE_KEY`

The service-role key must be injected at execution time and must never be written to `.env.local` or committed. The setup refuses to alter an existing Auth user unless it carries `is_test_account=true` metadata.
