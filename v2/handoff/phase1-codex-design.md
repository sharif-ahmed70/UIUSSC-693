# Codex prompt: design for blood service phase 1

Paste everything below the line into Codex, connected to the GitHub repository `sharif-ahmed70/UIUSSC-693`, branch `v2/blood-foundation`.

---

## Your role
Act as a world-class senior product designer with deep experience in mobile-first public-service and health products: the clarity of GOV.UK and NHS services, with the restraint and polish of today's best product teams. Design the way the best designers work in 2026:
- **Minimal on purpose.** Every element earns its place. One primary action per screen. Remove anything that doesn't help a stressed person finish the task. Whitespace and type hierarchy do the work, not boxes, shadows or colour.
- **Current, not trendy.** Clean type scale, generous touch targets, calm surfaces, subtle motion only where it explains a change. No gradients, glassmorphism, emoji, stock illustrations, ALL-CAPS labels everywhere, or decorative icons.
- **Brand-consistent.** Stay inside the club's existing look (tokens below). Refine it, don't replace it.
- **Self-critical.** Before finishing, review each screen against the brief: can a first-time user finish it one-handed in under a minute? Remove one more thing if you can.

You are working on UIUSSC, a university social services club website (Next.js + Tailwind 4). Your job is **design only**: produce static, mobile-first HTML mockups and short design notes. **Do not edit anything under `v2/web/` or `v2/supabase/`.** Another agent will implement your mockups.

## Git
- Start from the latest `v2/blood-foundation` (pull first).
- Put all your work in `v2/design/phase1/` and commit it with a clear message, e.g. `Add phase 1 design mockups`.
- If you run locally (IDE or CLI): commit on `v2/blood-foundation` and push to `origin`.
- If you run as a cloud task: open a pull request into `v2/blood-foundation`.
- Never commit secrets, `.env` files, real names, phone numbers or emails.

## Read first
- `v2/web/app/globals.css`: colour and type tokens. Use these exact values: charcoal `#151312`, ivory page `#fbf7f0`, white cards, orange `#ff6500` (fills), `#c2410c` (small orange text on white), blood red `#b3122e` (blood actions only), green `#1c7448`, muted `#5f5a55`, Georgia headings, Inter body.
- `v2/web/components/ui.tsx` (Button, Field, Notice, GroupLabel, inputClass) and `v2/web/components/content.tsx` (home-card, eyebrow, PageBanner). Reuse these shapes so the build is straightforward.
- Existing screens to match: `v2/web/app/(tool)/blood/new/RequestForm.tsx`, `v2/web/app/(tool)/blood/request/RequestView.tsx`, `v2/web/app/(tool)/coordinator/page.tsx`, `v2/web/app/(tool)/donor/[token]/DonorPortal.tsx`.
- `v2/DECISIONS.md` D9–D12 for the rules behind these screens.

## Who uses these screens
- A UIU student whose relative or friend needs blood, often stressed, on a phone, in a hospital corridor. Readability and big tap targets beat decoration.
- A club blood coordinator on a phone, clearing a short review list.
- A donor (student or campaign donor) registering themselves.

## Deliver: `v2/design/phase1/`
One self-contained HTML file per screen (inline CSS or Tailwind CDN `https://cdn.tailwindcss.com`), shown at 375px wide and also sensible at desktop width. Include every listed state on the same page, stacked with a small label above each state. Use fictional sample text only (e.g. "Example Hospital 3", "Test Student", numbers starting `010`).

1. `request-form.html`: new blood request. Existing fields (blood group grid, component, bags stepper, hospital, when needed, the "I will use numbers only for this request" checkbox) **plus**:
   - **Why is blood needed?** required, one of: Surgery, Thalassemia, Delivery, Accident, Dengue, Cancer, Anaemia, Other. Suggest chips or a select; pick what is fastest to tap.
   - **Your relation to the patient** required: Self, Family, Friend, Classmate, Other.
   - **Attendant's phone at the hospital** optional, hint: "If someone other than you is with the patient. Only the blood team sees it."
   - **Ward or bed** optional, max 60 characters.
   - States: empty, filled, error ("Choose why blood is needed and your relation to the patient.").
2. `request-search.html`: the request page's search area (header card with B+ label + donor cards already exist; design only the new part and how it sits under the cards). The search widens in steps and the student cannot skip ahead:
   - Step label always visible: "Searching: Shahbag (hospital area)" → "Shahbag + nearby areas" → "All of Dhaka".
   - State A: donors still free → no expand button, a quiet line "Call the donors on your cards first."
   - State B: no free donor left, step 1 → primary button "Search nearby areas (Dhanmondi, Mohakhali)".
   - State C: step 2 exhausted → button "Search all of Dhaka".
   - State D: city-wide and nothing left → message + the existing red "Get help" button emphasised.
3. `coordinator-reviews.html`: review list for coordinators. Each item: kind (Reported wrong number / Doesn't want calls / Donated recently, confirm date / Missed several calls / Misuse reported by donor / Repeated area mismatch), donor first name + blood group label, note, date. Actions per item: "Show number" (reveals one number, logged), "Donor is fine", "Remove donor" (destructive, needs a confirm step), "Dismiss". States: list, number shown, confirm-remove, empty list.
4. `donate.html`: `/donate` self-registration. States:
   - Logged out: why register (one short paragraph: only verified UIU students in need see your number, one at a time; pause or remove yourself any time) + "Continue with your email" button.
   - Form: first name, blood group (8 options), phone, areas you can travel to (checkbox chips, ~11 Dhaka areas), last donation date (optional), consent checkbox (required): "I agree that verified UIU students who need blood may see my number, one request at a time." Submit "Register as a donor".
   - Errors: missing consent, no area, "This number is already on our list. Ask the club for your personal link."
   - Already registered: "You're registered" + "Manage your donor details" button.
5. `coordinator-request-details.html`: the details block on the coordinator's request page: reason, relation, attendant phone (tap to call), ward, shown next to the existing requester block.

Also write `v2/design/phase1/NOTES.md` (max 1 page): spacing scale, component reuse map (which existing component each element maps to), any new component you propose with its states, and copy decisions.

## Rules
- English copy, plain words, sentence case, no exclamation marks, no emoji.
- Tap targets at least 48px high; text at least 15px; colour contrast AA; visible focus.
- Blood red only for blood actions ("Get help", "Show number", "Register as a donor"). Orange for club and navigation actions.
- Never show a donor's phone number on a student screen except right after "Show number" (that flow exists; do not redesign it).
- Do not use real names, phone numbers or emails anywhere.
- When done, reply with: the files you created, the commit (or pull request) link, and one screenshot per screen at 375px.
