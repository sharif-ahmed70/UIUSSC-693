# Antigravity prompt: build blood service phase 1 screens

Paste everything below the line into Antigravity. Run it **after** Codex runs 2 and 3 (see `codex-design-full-site.md`) are on `v2/blood-foundation`: the mockups are in `v2/design/system/`, `v2/design/blood/` and `v2/design/tools/`. If they are not there yet, build with the existing components and keep the layout simple.

---

You are implementing UI for an existing, tested backend. Repository: this workspace, branch `v2/blood-foundation`. App: `v2/web` (Next.js 16 App Router, React 19, Tailwind 4, Supabase via RPC only). Database: `v2/supabase` (local Supabase on Docker).

## Setup and checks
From the repository root (PowerShell):
```
npx -y supabase@3.4.0 start --workdir v2
npx -y supabase@3.4.0 db reset --workdir v2
npx -y supabase@3.4.0 test db --workdir v2
cd v2/web; npm install; npm run dev   # http://localhost:3100
```
Login codes for local testing appear at http://127.0.0.1:54324 (Mailpit). Use only fictional data (emails like `test2620001@bscse.uiu.ac.bd`, phones starting `010`).

## Hard rules
- **Do not edit migrations 01–08 or the existing tests.** If you truly need a database change, add `v2/supabase/migrations/2026…09_….sql` plus pgTAP tests in `v2/supabase/tests/`, and explain why.
- All data access goes through the RPCs below via `rpc()` in `lib/supabase/server.ts` from server actions. Never query `private.*`, never send a list of donor phones to the browser, never log phone numbers.
- English copy. Reuse `components/ui.tsx` (Button tones: blood, club, dark, go, plain, quiet; Field; Notice; inputClass; GroupLabel) and the tokens in `app/globals.css`. Follow `v2/design/system/DESIGN.md` and the mockups in `v2/design/blood/` and `v2/design/tools/` when present.
- Every new database error code gets a message in `errorMessages` in `lib/blood/text.ts`.
- Do not commit secrets, `.env` files, real names, numbers or emails.
- Before starting: `git pull origin v2/blood-foundation` so you have the mockups and the latest backend.

## Backend contracts (already in migration 08, tested)
- `create_blood_request(p_blood_group, p_component, p_units, p_hospital_id, p_needed_at, p_reason, p_patient_relation, p_attendant_phone = null, p_ward = null)` → snapshot.
  - `p_reason` ∈ `surgery | thalassemia | delivery | accident | dengue | cancer | anaemia | other` (required)
  - `p_patient_relation` ∈ `self | family | friend | classmate | other` (required)
  - Errors: `REQUEST_DETAILS_REQUIRED`, `INVALID_PHONE` (attendant phone), plus existing ones.
  - **The current form calls the old 5-argument version, so creating a request is broken until task 1 is done. Do task 1 first.**
- Snapshot (from `get_my_request`, `report_contact_outcome`, `expand_search`, …) now also has:
  - `request.reason`, `request.patient_relation`, `request.ward`
  - `search: { level: 'hospital' | 'nearby' | 'city', can_expand: boolean }`
  - `nearby_areas` still lists neighbouring areas not yet searched (`{id, name}`).
- `expand_search(p_request_id)` → snapshot. Moves hospital → all nearby areas → all of Dhaka. Allowed only when no free donor card is left. Errors: `DONORS_STILL_AVAILABLE`, `ALREADY_CITY_WIDE`, `REQUEST_CLOSED`.
- `add_nearby_area` now follows the same rule (`DONORS_STILL_AVAILABLE`); the UI should use `expand_search` instead.
- `coord_open_requests()` rows now include `reason`.
- `coord_request_timeline(id)` now includes `details: { reason, patient_relation, attendant_phone (E.164 or null), ward }`.
- `coord_review_items()` rows: `id, kind, donor_id, request_id, subject_user_id, note, created_at, donor_status, donor_name, blood_group, donor_source`.
- `coord_review_contact(p_item_id)` → `{ first_name, phone }` (logged; one number).
- `coord_resolve_review(p_item_id, p_action, p_note = null)` with `p_action` ∈ `confirm_ok | remove | dismiss` → updated review list. Errors: `NOT_AUTHORIZED`, `INVALID_ACTION`, `REVIEW_NOT_FOUND`.
- `register_as_donor(p_first_name, p_blood_group, p_phone, p_area_ids text[], p_last_donation_date date|null, p_consent boolean)` → `{ token, existing }`. Needs a logged-in user (any email). One donor per account; a second call returns the same donor (`existing: true`). Errors: `CONSENT_REQUIRED`, `NAME_REQUIRED`, `INVALID_GROUP`, `AREAS_REQUIRED`, `INVALID_AREA`, `INVALID_DATE`, `INVALID_PHONE`, `DUPLICATE_PHONE`, `PHONE_REMOVED_EARLIER`.
- `my_donor_link()` → `{ registered: false }` or `{ registered: true, token }`. The donor page is `/donor/{token}` (exists).
- Areas list for forms: `supabase.from('areas').select('id, name:name_en').order('name_en')` (public, read-only).

## Tasks (in this order)
1. **Request form** (`app/(tool)/blood/new/RequestForm.tsx`, `app/(tool)/blood/actions.ts` `createRequest`): add Why is blood needed (required), Relation to the patient (required), Attendant's phone (optional), Ward or bed (optional, max 60). Pass the 4 new params. Update `Snapshot` in `lib/blood/types.ts`.
2. **Search steps** (`app/(tool)/blood/request/RequestView.tsx` + a server action `expandSearch(requestId)` in `actions.ts`): replace the per-area "+ Area" chips with: a step label (hospital area / + nearby areas / all of Dhaka), the expand button only when `search.can_expand`, label "Search nearby areas (…names from nearby_areas)" at level hospital and "Search all of Dhaka" at level nearby, and the "call your cards first" line when not allowed. At level city with no free donor, emphasise "Get help".
3. **Coordinator request page** (`app/(tool)/coordinator/[id]/page.tsx`): show `details` (reason, relation, attendant phone as `tel:` link, ward). Coordinator list (`coordinator/page.tsx`): show the reason.
4. **Coordinator reviews** (`coordinator/page.tsx` review section + actions in `coordinator/actions.ts`): per item show kind (use the existing `reviewBn` map in `coordinator/page.tsx`, renamed to `reviewText`), donor first name, `GroupLabel`, note, date; buttons Show number (`coord_review_contact`, show the number inline with a `tel:` link, never store it), Donor is fine (`confirm_ok`), Remove donor (`remove`, with a confirm step), Dismiss (`dismiss`). Refresh the list after each action.
5. **Donor self-registration** `app/(tool)/donate/page.tsx` (+ form + server action):
   - Logged out: short explanation + button to `/login?next=/donate`.
   - Logged in: call `my_donor_link`; if registered, show "Manage your donor details" → `/donor/{token}`.
   - Otherwise the form (first name, blood group, phone, areas as checkboxes, last donation date, consent checkbox). On success `redirect('/donor/' + token)`. For `DUPLICATE_PHONE` show: "This number is already on our list. Ask the club for your personal link."
   - The login page hint says the UIU email is for the blood service; keep it, but on `/login?next=/donate` say any email works.
6. **Links**: on `app/join/page.tsx`, the home page "Become a Blood Donor" links, and the footer "Become a blood donor", point to `/donate` (keep the external donor form link only as a secondary option if `donor_form_url` is set).

## Acceptance (all must pass)
- `npx tsc --noEmit -p .` and `npm run build` in `v2/web`.
- `npx -y supabase@3.4.0 test db --workdir v2` (all tests pass).
- Manual on a 375px-wide window with local data:
  1. Verify a fictional student, create a request for **B+ at Example Hospital 1 (Mirpur)** with reason and relation → cards appear.
  2. Open each number and report "Can't donate today" until no free card is left → "Search nearby areas" appears → press it → new cards; repeat → "Search all of Dhaka".
  3. As a coordinator (grant with SQL: `insert into private.user_roles (user_id, role) select id, 'blood_coordinator' from auth.users where email = '<your test email>';`), open the request: details show; review list: Show number, Donor is fine, Remove donor, Dismiss all work.
  4. Log in with a fictional Gmail at `/donate`, register → lands on the donor page; visiting `/donate` again shows "Manage your donor details".
- No phone number appears in any page HTML except: the opened donor number, the coordinator's requester/attendant/review numbers.

## Finish
Commit on `v2/blood-foundation` with a clear message and push to `origin v2/blood-foundation`. Reply with: the commit link, files changed, test/build output summary, and screenshots of the 4 manual checks.
