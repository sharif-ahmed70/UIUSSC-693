# Codex prompts: design for the whole UIUSSC website

The whole site is designed in Codex runs, one after another. Each run builds on the last one's design system, and quality stays high when each run has a focused scope.

- **Run 1A: three visual directions** → the club picks one
- Run 1B: design system + public website in the chosen direction
- Run 2: blood service (student side) + donor pages + login
- Run 3: coordinator + content editor

Note: the first Run 1 attempt (pull request #2, branch `design/uiussc-public-mockups`) came out too plain and flat. Run 1A and 1B replace it: Codex should keep working on that same branch and pull request, reusing its page structure and content but redesigning the look.

For each run, paste the **Common brief** followed by that run's section into Codex. Codex must be connected to the GitHub repository `sharif-ahmed70/UIUSSC-693`, branch `v2/blood-foundation`. Start the next run only after the previous run's work is on that branch (pushed, or its pull request merged).

---

## Common brief (paste every time)

### Your role
Act as a world-class senior product designer who designs first and foremost for **people in Bangladesh**. Our users' habits, devices and conditions come first. Look at good work from anywhere in the world (public-service, health, fintech, community apps), but borrow a pattern only when it works better for our users, and improve on it when you can. Never copy a foreign pattern just because it is popular there.

### Who uses this, and where
- **UIU students in Dhaka** (18–26), their families and the club's own volunteers. Many read Bangla first: the site is in English, so keep the English short and plain, with common words and one idea per sentence.
- **Phones first, mostly Android**, including budget phones with 360px-wide screens, small storage and older browsers. Design at **360px** first; it must also work at 1280px.
- **Mobile data that is slow, patchy or costly.** Pages must stay light: CSS gradients instead of heavy images, lazy images, few font weights, usable before images load.
- **Bright light and noisy places**: hospital corridors, rickshaws, campus. High contrast, large text and big tap targets matter more than subtle styling.
- **Familiar patterns win.** People here use bKash, Nagad, Pathao, Foodpanda, Facebook and Messenger every day: clear step-by-step flows, one big button at the bottom, tap-to-call, short confirmations. Use what they already know.
- **Phone calls are how things get done.** Calling a donor, the blood team or the hospital must always be one tap.
- **Local formats**: phone numbers like `01XXX-XXXXXX`, 12-hour time ("2:30 pm"), dates like "1 December", Dhaka area names, 999 for emergencies.
- **Trust and privacy are sensitive.** People worry about their numbers being shared or misused. Make it obvious, in plain words, who can see what.

### Art direction: modern, colourful, friendly
The club wants a **modern, vibrant, user-friendly** site that feels like a 2026 product made by young people who care, not a plain template or a government form. Think of the warmth and friendliness of the best consumer apps and the polish of the best product sites, made for Dhaka.
- **Colour with energy.** Keep the brand orange `#FF6500` as the hero colour and build a gradient family around it, for example:
  - *Sunrise*: `#FF6500 → #FF8F3F → #FFC15E` (highlights, light sections, progress)
  - *Ember*: `#FF6500 → #E8336B` (primary buttons, hero accents)
  - *Night*: deep indigo-charcoal `#120D22 → #1E1538` for dark sections, with soft orange and rose glows (radial or mesh gradients)
  - *Fresh*: teal `#14B8A6` for "running now", success and progress
  - *Blood*: `#E11D48 → #9F1239`, only for blood actions
  You may tune these values, add tints, or propose better ones, as long as text passes AA contrast.
- **Depth and life.** Gradient mesh heroes, soft glows, cards with 16–24px radius and soft colour-tinted shadows, a glass (blurred) sticky header over the hero, gradient borders or underlines for emphasis, image cards with a gradient overlay so text stays readable.
- **Modern layouts.** Bold hero with a photo collage or framed image, bento grid for areas of service, campaign cards with image + "days left" progress bar, big animated impact numbers, horizontally scrolling card rows on mobile, a clear sticky action on mobile where it helps.
- **Type.** Choose a modern display font that suits a youthful club (e.g. Plus Jakarta Sans, Sora, Outfit, Manrope) or keep a serif if a direction calls for it; Inter or the same family for body. At most 2 font families and 3 weights in total, so pages stay light.
- **Aesthetic, with motion that feels good.** Users should feel the site is alive and cared for. Use small, smooth, purposeful animations:
  - Hero: headline and buttons fade-and-rise in a short stagger on load (one sequence, under 800ms total); the gradient mesh drifts very slowly (20–30s loop, barely noticeable).
  - Scroll: sections and cards fade-and-rise once as they enter the screen (IntersectionObserver, 300–400ms, small 12–16px movement).
  - Cards: hover/press lift with a soft coloured glow; image zooms 1.03 inside its frame on hover.
  - Numbers: impact numbers count up when they first appear; the campaign "days left" bar fills from 0.
  - Buttons: gentle press (scale 0.97), gradient shifts on hover, focus ring animates in.
  - Mobile menu slides down with a fade; toasts and notices slide in; images show a soft shimmer placeholder until loaded.
  - Timing 150–400ms, ease-out (e.g. `cubic-bezier(0.22, 1, 0.36, 1)`); CSS first, tiny vanilla JS only where needed. No heavy parallax, no autoplay carousels, nothing that delays reading or tapping.
  - Everything turns off under `prefers-reduced-motion: reduce`.
- **Keep it fast.** Gradients and glows are CSS (no image weight). Images lazy-load and have a gradient placeholder. The page must be usable on a slow connection before images arrive.
- **Brand mark stays.** Keep the "US" logo mark and the UIUSSC name; you may modernise the mark's shape and colour (e.g. orange gradient tile).
- **Avoid**: the generic purple-blue "AI startup" gradient everywhere, gradient-filled body text, low-contrast text on gradients, emoji as icons, cluttered stock illustrations, every section looking the same.
- **Self-critical.** Before finishing, check each screen: does it look modern and inviting next to the best apps students use daily? Can a first-time visitor understand it in 5 seconds and finish the task one-handed on a phone?

### The product
UIUSSC is the social services club of United International University (Dhaka). The site has:
- a **public website**: what the club does, what is running now (campaigns), news and notices, gallery, how to join;
- a **blood service**: verified UIU students who need blood see donor cards and open one donor number at a time, call the donor themselves, and report how the call went;
- **donor pages**: donors register, update details, pause, or remove themselves;
- **coordinator pages**: the club's blood team handles help requests and reported donors;
- a **content editor**: club members publish campaigns, updates, photos and the committee from their phones.
All visible copy is English.

### Read first (do not edit)
- `v2/web/app/globals.css`: current tokens: charcoal `#151312`, navy `#161b2a`, ivory `#fbf7f0`, sand `#f2eee8`, line `#e6e0d7`, muted `#5f5a55`, orange `#ff6500` (fills), `#c2410c` (small orange text on white), blood red `#b3122e` (blood actions only), green `#1c7448` / `#39a852`, amber `#8a5200`; Georgia headings, Inter body.
- `v2/web/components/` (`NavBar.tsx`, `SiteChrome.tsx`, `ui.tsx`, `content.tsx`, `TeamHours.tsx`, `ImageUpload.tsx`)
- Every page in `v2/web/app/**/page.tsx` and its components, to see the real content, fields and states.
- `v2/DECISIONS.md` (rules the screens must respect) and `v2/README.md` (page list).
- To see the current site running: `v2/README.md` "লোকালে চালানো" (local run) section.

### Deliverables and format
- Self-contained static HTML mockups (Tailwind CDN `https://cdn.tailwindcss.com` or inline CSS), one file per screen, in the folders named in your run.
- Show each screen at 360px wide; it must also look right at 1280px. Put all of a screen's states on the same page, stacked, each with a small grey label above it.
- Fictional sample content only: "Example Hospital 3", "Test Student", phones starting `010`, emails like `name2620001@bscse.uiu.ac.bd`.
- Accessibility: tap targets at least 48px high, body text at least 15px, AA contrast, visible focus, labels on every input.
- Blood red (and the Blood gradient) only for blood actions. Orange / Ember for club actions.

### Git
- Pull the latest `v2/blood-foundation` first.
- Only add files under `v2/design/`. **Never edit `v2/web/` or `v2/supabase/`.** Another agent implements your designs.
- Commit with a clear message. Running locally (IDE or CLI): commit on `v2/blood-foundation` and push to `origin`. Running as a cloud task: open a pull request into `v2/blood-foundation`.
- Never commit secrets, `.env` files, real names, phone numbers or emails.
- When done, reply with: the files you created, the commit or pull request link, and one 360px screenshot per screen.

---

## Run 1A: three visual directions (the club picks one)

Branch: keep working on `design/uiussc-public-mockups` (pull request #2).
File: `v2/design/system/directions.html`, plus a 360px and a 1280px screenshot of each direction in `v2/design/screenshots/`.

Make **three clearly different directions**, each following the art direction above. For each, show the same slice so they can be compared side by side: the header (with logo and "Request Blood"), the home hero, one running-campaign card with days-left progress, the areas-of-service block, an impact-numbers block, the primary/secondary/blood buttons, and the footer. Give each a name and a 3-line description (mood, colours, type). Suggested starting points (you may do better):
- **A. Night glow**: dark indigo hero with orange and rose mesh glows, light content sections, bold modern sans.
- **B. Sunrise light**: bright, airy, ivory-to-peach gradients, white floating cards, orange-to-rose buttons, friendly rounded type.
- **C. Bold blocks**: confident colour blocks (orange, deep indigo, teal) in a bento layout, big type, playful but clean.

Stop after Run 1A and reply with the screenshots. Do not redesign the other pages until the club chooses.

## Run 1B: design system + public website (chosen direction)

Before pasting, add one line under the Common brief: `Chosen direction: <A, B or C>, plus these changes: …`
Branch: `design/uiussc-public-mockups` (pull request #2). Replace the earlier flat versions of these files.
Folder: `v2/design/system/` and `v2/design/public/`

1. `system/DESIGN.md` (max 2 pages) and `system/index.html` (a living style sheet):
   - Final colour tokens and gradient tokens with names and roles, and where each gradient may be used.
   - Type scale for the chosen fonts (sizes, weights, line heights for mobile and desktop).
   - Spacing scale, radii, borders, shadows and glows, layout widths and grid, motion tokens (durations, easing).
   - Components with every state (default, hover, focus, disabled, loading, error): buttons (primary orange, dark, blood, secondary, text link), inputs, select, checkbox and radio chips, form field with hint and error, notice (info, success, warning, error), status chip, card, page banner, section heading, empty state, header (desktop and the mobile menu open/closed with the always-visible "Request Blood" button), footer.
   - A short "rules" list another developer can follow without asking you.
2. Public pages in `public/`, using the system:
   - `home.html`: hero (club name, tagline, primary "Join as a Volunteer", secondary "Explore Campaigns", link "Become a Blood Donor"); the running campaign card (and the "no campaign running" state); who we are and values; areas of service (blood support, relief drives, community campaigns); impact numbers from completed campaigns; latest updates; get-involved band.
   - `campaigns.html`: list grouped Running / Coming up / Past; empty state.
   - `campaign.html`: one campaign in 3 states at the same link: **running** (when, where, how to take part with up to 3 ways and sign-up links, days left), **ended, results soon**, **completed** (results numbers, thank-you note, photos, updates timeline).
   - `updates.html` (All / Notices / News filter, pinned item, empty state) and `update.html` (one update with photo and link to its campaign).
   - `gallery.html`: albums by campaign plus other photos; empty state.
   - `about.html`: about text; committee by year with year switcher.
   - `join.html`: join a running campaign, volunteer, become a blood donor (links to `/donate`), contact block.
   - `not-found.html`.

## Run 2: blood service, donor pages, login

Folder: `v2/design/blood/`. Use `v2/design/system/` from Run 1B. The blood screens use the same modern look, but calmer: the person may be in an emergency, so clarity and speed come before decoration (keep gradients to the header and primary actions).

Context: only verified UIU students can request. A request shows 3 donor cards (no numbers). The student opens **one number at a time**, the phone dialer opens, and they must report how the call went before the next number opens. If no free donor is left, the search widens in steps: hospital area → nearby areas → all of Dhaka. "Get help" (asks the blood team) is always available. Students are often stressed, on a phone, in a hospital corridor.

1. `login.html`: email → 6-digit code; states: email, typo suggestion ("Did you mean …@bscse.uiu.ac.bd?"), code sent, wrong code.
2. `blood-start.html`: `/blood` states: logged out (what this is, 4 steps, "Start with your UIU email"); **service closed** (call / Facebook / email the blood team, "while you wait" tips, 999 note); logged in with Gmail (use your UIU email instead); verify once (name, student ID, phone); verified (start a new request, last request status); suspended.
3. `request-form.html`: blood group (8), what is needed (whole blood / red cells / platelets / plasma), bags stepper, hospital, when needed (quick chips + date-time), **why blood is needed** (Surgery, Thalassemia, Delivery, Accident, Dengue, Cancer, Anaemia, Other: required), **relation to the patient** (Self, Family, Friend, Classmate, Other: required), attendant's phone (optional), ward or bed (optional), the "I will use donor numbers only for this request" checkbox; states: empty, filled, errors.
4. `request.html`: the live request page:
   - Header: blood group label, bags and component, hospital and area, needed time, reference, progress ("1 agreed, 1 more needed").
   - Donor card states: available ("Show number"), locked ("tell us how the last call went first"), busy (talking to someone else), opened (number shown large with a Call button, "held for you until 2:30 pm", outcome buttons: No answer (enabled after 60 s with a countdown), Asked me to call later (30 min / 1 h / 3 h), Can't donate today, Can't come to this area, Donated recently, Wrong number, Doesn't want calls, Agreed to donate), agreed (with "Donation done"), final outcomes.
   - Search step area: label (hospital area / + nearby / all of Dhaka); "call your cards first"; "Search nearby areas (Dhanmondi, Mohakhali)"; "Search all of Dhaka"; nothing left anywhere.
   - Quota line ("You can open 3 more new numbers in 24 hours"), limit reached, team offline notice.
   - Sticky "Get help" with optional note; help sent state.
   - Close request (Arranged elsewhere / No longer needed, with confirm) and the closed/fulfilled/expired end states.
5. `donate.html`: `/donate` self-registration: logged out explanation + continue with email; form (first name, blood group, phone, areas as chips, last donation date, required consent); errors (no consent, no area, number already on our list); already registered → manage details.
6. `donor.html`: the donor's personal page: on/off the call list, "N students received your number in 30 days", questions from reports (e.g. please confirm your number), update details, pause (1 week / 1 month / until I resume), give or withdraw consent, report an unwanted call, remove me (with confirm), removed state, expired link.

## Run 3: coordinator and content editor

Folder: `v2/design/tools/`. Use `v2/design/system/` from Run 1B. These are used by a few club members, often on phones; efficiency and clarity matter more than visuals.

1. `coordinator.html`: open requests list (help-requested first, stalled > 2 h flag, reason, area, needed time, numbers opened, still needed); empty state; review list with item kinds (reported wrong number, doesn't want calls, donated recently, missed several calls, misuse reported, repeated area mismatch) and actions: Show number (one number, logged), Donor is fine, Remove donor (confirm), Dismiss; empty state.
2. `coordinator-request.html`: one request: header, request details (reason, relation, attendant phone tap-to-call, ward), requester (name, ID, phone), numbers opened with outcomes, event timeline, actions (grant 1–3 extra numbers with a reason, add an area, show a donor's number to call, close as arranged elsewhere).
3. `editor.html`: editor home: + New update, + New campaign, campaign list with status, recent updates, link to site details; not-an-editor state.
4. `editor-campaign.html`: create/edit campaign: name, link name, summary, start/end, place, up to 3 ways to take part, cover photo upload (with uploading/progress/error), publish toggle, save; when it ends: results (up to 3 number + label), thank-you note, "Complete campaign and publish results" / "Reopen"; photos grid with add and remove.
5. `editor-update.html`: create/edit update: News/Notice, title, link name, text, related campaign, pin, photo, publish, save, delete with confirm.
6. `editor-site.html`: site details form (tagline, about, office, email, phone, Facebook, volunteer form link, donor form link) and committee by year (list with remove, add member).
