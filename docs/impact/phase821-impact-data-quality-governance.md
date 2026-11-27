# Phase 8.2.1: Impact Data Quality and Governance

## Purpose

Phase 8.2.1 adds an internal governance layer to the existing Phase 8 impact system. It does not create a second impact source of truth. `event_impact_records`, existing category mappings, SDG mappings, and the Phase 8.2 analytics RPCs remain authoritative.

All impact data is confidential. The module has no public route, public API, or direct browser access to impact tables.

## Internal Routes

- `/admin/impact` manages impact records and their lifecycle.
- `/admin/impact/quality` shows completeness, missing-event alerts, verification work, correction requests, and annual reporting readiness.
- `/admin/impact/dashboard` remains the internal analytics dashboard.

Every route is protected by the existing admin shell and the `impact.view` capability. Management and reviewer controls are rendered only when the server reports `impact.manage` or `impact.verify` through the existing effective-permission system.

## Lifecycle

The governed record lifecycle is:

```text
draft -> submitted -> under_review -> verified -> published
                       |               |
                       |               +-> audited correction request
                       +-> correction_required -> draft
                       +-> rejected -> draft
```

Submission requires:

- An existing eligible completed event.
- An impact summary.
- At least one impact category.
- Participant, volunteer, and beneficiary counts greater than zero.

SDG mapping, operational contribution, budget, and donation data improve completeness but remain optional.

## Completeness

`get_impact_completeness()` calculates the score on the server. Reads do not write data. The score combines:

- Impact summary: 20%
- Impact category: 15%
- Participant data: 15%
- Volunteer data: 15%
- Beneficiary data: 15%
- SDG mapping: 10%
- Canonical operational contribution: 10%

The quality dashboard uses the same server result for queue and annual readiness reporting.

## Correction Governance

Verified and published records cannot be edited through normal save operations. A manager creates an `impact_correction_requests` row containing safe old and proposed snapshots plus a reason. A different authorized reviewer approves or rejects it.

Approved corrections are applied atomically and create audit events. Self-approval is rejected. Only approved correction transactions can alter a record after its reporting year is finalized.

## Reporting Periods

`impact_reporting_periods` controls annual readiness:

```text
draft -> reviewed -> finalized
```

Review and finalization require:

- No eligible completed event without an impact record.
- No unverified impact record.
- No pending correction request.

A finalized period cannot be reopened through the normal transition RPC. Normal record changes are frozen; audited correction review remains available.

## Privacy Boundary

Direct privileges are revoked from `anon`, `authenticated`, and `public` for:

- `event_impact_records`
- `impact_correction_requests`
- `impact_reporting_periods`
- Existing impact category and mapping tables

The frontend uses server components and server actions. Queries call permission-gated security-definer RPCs. No impact data is fetched directly from a client component.

Controlled advisor and PDF/Excel exports remain governed by the Phase 8.2 internal export boundary and audit logging. This phase adds no public report or public statistics surface.

## Database Files

- Migration: `supabase/migrations/202607170023_phase821_impact_data_quality_governance.sql`
- Acceptance test: `supabase/drafts/202607170023_phase821_impact_data_quality_security_tests.sql`

## Verification

The rollback-only acceptance suite verifies:

- Anonymous and unauthorized staff cannot access quality data.
- Authenticated roles have no direct impact-table privileges.
- Submission completeness and event eligibility are enforced.
- Records must enter review before verification.
- Self-verification and self-correction approval fail.
- Approved corrections update the record atomically.
- Annual review and finalization freeze normal edits.
- Approved corrections still work after finalization.
- Required governance audit events are written.

Phase 8.1, Phase 8.2, and internal privacy regression suites are rerun with this suite.
