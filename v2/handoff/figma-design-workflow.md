# UIUSSC website design in Figma (Professional, Full seat)

Replaces the Codex design prompts. Design happens in Figma; Antigravity builds from the approved Figma frames.

## Workflow

| Step | Tool | What | Model / setting |
| --- | --- | --- | --- |
| 0 | FigJam (10–15 min) | Moodboard: 3–5 sites you like (screenshots), 10–15 real club photos, the logo | – |
| 1 | **Figma Make** | Prompt A: the home page, desktop 1440px | Opus (best for complex, first-time prompts) |
| 2 | Figma Make | Refine with short prompts (B1–B6), one change at a time | Gemini Fast or Auto for small edits |
| 3 | Figma Design | Bring the approved home page in as layers; turn it into a real system: variables (colour, spacing, radius), text styles, 12/8/4-column grids, components with auto layout and variants | Manual, ~1–2 hours |
| 4 | Figma Make | Other pages one by one (Prompt C), attaching the approved home page as the reference | Opus for each new page, Gemini Fast for tweaks |
| 5 | Dev Mode + MCP | Antigravity reads the frames through the Figma MCP server (desktop app, Dev Mode panel) and builds the Next.js pages | Claude writes the Antigravity prompt after approval |

Credits: a Full seat has about 3,000 AI credits a month. One strong first prompt and small, targeted follow-ups use far fewer credits than many vague attempts.

Photos matter more than any colour choice. Use real club photos wherever possible. AI-generated people (Gemini, GPT) are fine only as temporary placeholders and must never appear on the live site as if they were club members.

---

## Prompt A: home page (Figma Make, model Opus)

```
Design and build the home page of a public website for UIUSSC, the social services club of United International University (UIU) in Dhaka, Bangladesh. Students in the club run winter-clothes drives, relief work, community campaigns and a blood donation service for UIU students.

WHY THIS PAGE EXISTS
Visitors should understand in 5 seconds what the club does and what is happening now, feel the club is trustworthy and alive, and take one action: volunteer, explore a campaign, request blood, or become a blood donor.

WHO VISITS
- UIU students (18–26) and their families in Dhaka, many reading English as a second language (keep copy short and plain).
- Partners and donors judging whether the club is credible.
- Many on laptops, many on budget Android phones with slow data.

FORMAT
- A real desktop website first: 1440px wide frame, wide hero, multi-column sections, proper top navigation. Then responsive at 768px and 390px (not a stretched phone layout).
- Single page, React + Tailwind. Light: lazy-loaded images, no video.

LOOK AND FEEL (you decide the specifics)
Modern, aesthetic, colourful, warm and genuinely user-friendly; the quality of a top design studio and the best social-impact websites. Choose the colour palette, typography, layout and imagery yourself and keep them consistent. The club's colour is orange and its logo mark is the letters "US" in a square tile next to the name "UIUSSC"; keep both recognisable (you may refine the mark). Avoid generic AI-looking layouts: no centred text stacks everywhere, no rows of identical cards, no random geometric shapes, no purple-blue gradients, no emoji icons.

MOTION
Tasteful, purposeful animation that makes the page feel alive: entrance on load, reveal on scroll, hover/press feedback on cards and buttons, numbers counting up. Short and smooth; never blocks reading or clicking; respects prefers-reduced-motion.

SECTIONS (content is fixed, layout is yours)
1. Header: logo, nav (Home, About, Campaigns, Updates, Gallery), "Join UIUSSC" button, and a "Request Blood" button that is always visible and clearly different from the club buttons. Mobile menu.
2. Hero: "Serving humanity, building community." UIU students volunteering for people across Dhaka. Buttons: "Join as a Volunteer" (primary), "Explore Campaigns" (secondary), link "Become a Blood Donor". Strong photo-led visual.
3. Running now: campaign card for "Winter Warmth Drive", 9–14 December, UIU Student Centre, 5 days left, ways to help: donate warm clothes, volunteer on sorting day. Button "How to take part".
4. Who we are: two short sentences about the club + four values: Compassion, Responsibility, Collaboration, Impact.
5. Areas of service: Blood donation support, Relief and donation drives, Community campaigns (each with one line and a link).
6. Impact: 180 items collected, 70 families reached, 32 volunteers (from the last campaign).
7. Blood service: "Need blood? Verified UIU students can find donors and call them directly. Donor numbers are shown one at a time, and donors can pause or leave any time." Buttons "Request Blood", "Become a Donor". Calm and trustworthy, not alarming.
8. Latest updates: 3 items (one pinned notice "Volunteer meeting on Thursday", news "First week: clothes are coming in", news "Blood camp results").
9. Get involved band: Volunteer, Donate, Partner with us.
10. Footer: UIUSSC, United International University, Dhaka; links; Facebook; email contact@example.org.

IMAGES
Use high-quality Unsplash photos of young people volunteering and community work in South Asia as placeholders (loaded with width parameters).

ACCESSIBILITY
AA contrast including text on photos and colour backgrounds, visible focus states, alt text, 48px touch targets on mobile, body text at least 16px on desktop.
```

## Prompts B: refinement (one at a time, model Gemini Fast or Auto)

Use only the ones you need, and say what must **not** change.

```
B1  Improve visual hierarchy: make the hero headline and the primary button the clear first and second things the eye sees. Do not change the content or other sections.
B2  Tighten spacing to an 8px rhythm: consistent section padding (desktop 120px top/bottom, mobile 64px), consistent gaps inside cards. Do not change colours or content.
B3  Make the "Running now" campaign the most eye-catching block after the hero: add a days-left progress bar and a photo. Do not change other sections.
B4  Refine motion: one smooth staggered entrance in the hero, scroll reveals for sections (once, 400ms, 16px rise), hover lift on cards, count-up on impact numbers. Disable all of it under prefers-reduced-motion. Do not change layout.
B5  Check the 390px mobile layout: nothing cramped, buttons full width where it helps, "Request Blood" always reachable, mobile menu works. Do not change desktop.
B6  Check every text on a photo or coloured background for AA contrast and fix any that fails, using overlays rather than changing the photos.
```

## Prompt C: next pages (attach the approved home page, model Opus)

```
Using the attached home page as the design system (same colours, type, spacing, components and motion; do not invent new styles), design the [PAGE NAME] page at 1440px, responsive to 768px and 390px.

Content: [paste the page's content list from v2/handoff/codex-design-full-site.md, Run 1B / 2 / 3]

Keep the header and footer exactly as on the home page.
```

Pages in order: Campaigns list → Campaign detail (running / ended / completed states) → Updates + Update detail → Gallery → About → Join → 404 → Blood pages → Donor pages → Coordinator → Editor.
