# Codex prompt: professional home page design (desktop website first)

Use model **Astra**, reasoning **high**. Paste everything below the line into a **new** Codex task connected to `sharif-ahmed70/UIUSSC-693`, branch `design/uiussc-public-mockups` (pull request #2).

---

## Context
UIUSSC is the social services club of United International University (UIU), Dhaka, Bangladesh. Students run winter-clothes drives, relief work, community campaigns and a blood donation service. We are building the club's **public website**. Previous design attempts in this branch (`v2/design/system/directions.html`, `v2/design/public/*.html`) were rejected: they looked amateur, flat and like phone screens stretched onto a desktop. **Ignore them completely.**

## Your task
Design **one page only, the home page**, to the standard of a professionally designed, award-quality nonprofit website, as a single high-fidelity HTML file. Do it once, do it well. We will review it in a browser before any other page is designed.

## Who it is for
- Students and families in Dhaka who want to help or need blood, plus partners and donors judging whether the club is credible.
- Many visitors will use budget Android phones on slow data, many others laptops. It is a **website**: design the desktop experience first (1440px), then make it fully responsive to tablet (768px) and phone (390px, down to 360px).
- Copy is English, short and plain (many readers are Bangla-first).

## Quality bar
It must look like it came from a top design studio, and sit comfortably next to the best nonprofit and social-impact websites in the world. The visual direction (colour, type, layout, imagery, motion) is **yours to decide** from your own research and judgement. Do not copy any site, and do not default to generic AI-looking layouts (centred text stacks, three identical cards, random geometric shapes, purple-blue gradients). Every decision should have a reason you can explain.

## What the home page must contain (content, not layout)
1. Header: UIUSSC name with a "US" logo mark (you may redesign the mark), navigation (Home, About, Campaigns, Updates, Gallery), a "Join UIUSSC" action, and a **Request Blood** action that is always visible and clearly different from the club actions. A proper mobile menu.
2. Hero: who the club is and why it matters, with primary action "Join as a Volunteer", secondary "Explore Campaigns", and a link "Become a Blood Donor". Strong, real-feeling imagery.
3. Running now: the current campaign (sample: "Winter Warmth Drive", 9–14 December, UIU Student Centre, 5 days left, ways to help: donate clothes, volunteer). Also design the state when no campaign is running.
4. Who we are: a short story and the club's values (compassion, responsibility, collaboration, impact).
5. Areas of service: blood donation support, relief and donation drives, community campaigns.
6. Impact: numbers from past campaigns (sample: 180 items collected, 70 families reached, 32 volunteers).
7. Blood service: a short, trustworthy explanation: only verified UIU students can request; donors' numbers are shown one at a time; donors can pause or leave any time. Actions: "Request Blood", "Become a Donor".
8. Latest updates: 2–3 notices or news items.
9. Get involved: volunteer / donate / partner.
10. Footer: club details, links, social, contact.

## Imagery
- Use high-quality placeholder photography of students volunteering and community work in South Asia from Unsplash (free licence), loaded from `images.unsplash.com` with width parameters so they stay light. Mark each with a comment `<!-- placeholder: replace with club photo -->`. The club will replace them with real photos.
- No stock illustrations, no clip art, no emoji icons. If you use icons, use one consistent, clean icon set (inline SVG).

## Motion
Modern, smooth, purposeful animation that makes the site feel alive and pleasant: you choose what and where. Short and smooth, never blocking reading or clicking, and fully disabled under `prefers-reduced-motion`. You may use a small, well-known library from a CDN (for example GSAP or Motion) if it clearly helps; otherwise CSS and a little vanilla JS.

## Technical
- One self-contained file: `v2/design/public/home.html`. Tailwind via CDN (`https://cdn.tailwindcss.com`) or your own CSS. Google Fonts allowed (at most 2 families, few weights).
- Real responsive layout (not a stretched phone layout): desktop 1440px, tablet 768px, phone 390px and 360px.
- Accessibility: semantic HTML, AA contrast (including text on images and gradients), visible focus, alt text, 48px tap targets on touch sizes, body text 16px+ on desktop and 15px+ on phones.
- Fast: lazy-load below-the-fold images, no heavy video, no layout shift.
- Fictional content only: no real names, phone numbers or emails.

## Process (required)
1. Research and decide a direction; write `v2/design/system/DESIGN.md` (max 1 page): the idea, colour and type choices with reasons, motion principles.
2. Build `home.html`.
3. Render it in a real browser at 1440px and 390px, take screenshots, and **critique them honestly** against the quality bar: hierarchy, spacing, alignment, colour, typography, imagery, motion, responsiveness. Fix what you find. **Repeat this critique-and-fix loop at least twice** before replying.
4. Delete the rejected files from earlier attempts (`v2/design/system/directions.html`, the old `v2/design/public/*.html` except your new `home.html`, and old screenshots) so the branch only holds the new work.
5. Commit to `design/uiussc-public-mockups` so pull request #2 updates. Never commit secrets or `.env` files.

## Reply with
- Full-page screenshots at 1440px and 390px (save them in `v2/design/screenshots/`).
- 5–8 lines on the direction and why it suits this club and its visitors.
- What you improved in each critique round.
