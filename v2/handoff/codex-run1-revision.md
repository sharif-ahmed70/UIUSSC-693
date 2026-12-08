# Codex follow-up: redo Run 1 with a modern, colourful look and animation

Send the message below in the **same Codex task** that made pull request #2 (branch `design/uiussc-public-mockups`). If that task is closed, start a new one and paste the Common brief from `v2/handoff/codex-design-full-site.md` first.

---

Thanks for the first pass. The structure and content are good, but the club finds the look too plain and flat. It doesn't feel modern or inviting yet. Please redesign the look; keep the page structure and copy.

1. Pull the latest `v2/blood-foundation` and read the updated brief in `v2/handoff/codex-design-full-site.md`: especially **Art direction: modern, colourful, friendly** and **Aesthetic, with motion that feels good**. It replaces the earlier "minimal, no gradients" instruction.
2. Do **Run 1A** from that file: `v2/design/system/directions.html` with **three clearly different visual directions** (for example Night glow, Sunrise light, Bold blocks), each showing the same slice: header, home hero, running-campaign card with days-left bar, areas of service, impact numbers, buttons (primary, secondary, blood), footer.
3. Make it **aesthetic and alive**:
   - Use the brand orange `#FF6500` with a gradient family (orange→amber, orange→rose, deep indigo night sections with soft orange/rose glows, teal for "running now", blood red gradient only for blood actions).
   - Add soft depth: rounded 16–24px cards, colour-tinted shadows, a blurred glass header over the hero, image cards with gradient overlays.
   - Add the animations listed in the brief in each direction: hero load stagger, slow gradient drift, scroll fade-and-rise, card hover lift and glow, count-up numbers, filling progress bar, button press, mobile menu slide, image shimmer. Keep them smooth and short (150–400ms) and switch them off for `prefers-reduced-motion`.
   - Keep it fast on budget Android phones and slow data: CSS gradients, lazy images, at most 2 font families and 3 weights.
4. Text on gradients must pass AA contrast. Tap targets at least 48px. Design at 360px first, check at 1280px.
5. Commit to the same branch so pull request #2 updates. Reply with a 360px and a 1280px screenshot of each direction, plus a short note on which one you recommend and why.

Stop after the three directions. The club will choose one before you redo the full system and public pages (Run 1B).
