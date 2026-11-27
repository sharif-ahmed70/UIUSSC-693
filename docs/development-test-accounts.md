# Development Test Accounts

The provisioning script at `scripts/provision-development-test-accounts.mjs` creates two disposable accounts in the linked **development** Supabase project. It refuses to run unless both `UIUSSC_ENABLE_DEV_TEST_ACCOUNTS=true` and `UIUSSC_ENVIRONMENT=development` are set, and it requires a server-side service-role key at execution time. The key is never stored by the script.

The Volunteer Head account follows the normal verified Panel Member registration flow and is approved through `review_panel_member_registration()`. Its official position and department membership provide capabilities through the existing permission policies. No direct permission or platform-role row is inserted.

The UIU Student account intentionally has no `volunteer_profiles` row. This is required by the current account resolver: an approved `ui_student` registration with verified Auth identity and no volunteer profile is routed to `/student/dashboard`.

The script is idempotent for users carrying `is_test_account=true` metadata and refuses to modify an existing non-test user with either test email address.
