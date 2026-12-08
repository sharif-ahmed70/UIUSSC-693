# UIUSSC design system

Build for a 360 px screen first. Keep the club’s charcoal header and footer, orange US mark, ivory canvas and Georgia headings. Use the [living style sheet](index.html) to review component states and the [home mockup](../public/home.html) to see them together.

## Color

| Token | Value | Use |
| --- | --- | --- |
| Ink / navy | `#151312` / `#161b2a` | Main text, dark surfaces / information and light-surface focus ring |
| Paper / sheet / sand | `#fbf7f0` / `#ffffff` / `#f2eee8` | Page / fields and cards / quiet sections |
| Line / control edge / muted | `#e6e0d7` / `#766d63` / `#5f5a55` | Dividers / visible control boundaries / supporting text |
| Club / hover / club text / tint | `#ff6500` / `#e85d00` / `#c2410c` / `#fff1e8` | Brand fills / rollover / links on light surfaces / selected choices |
| Club on sand | `#af390a` | Small orange links on sand for AA contrast |
| Dark-surface club text / focus | `#ffad7b` / `#ff9d63` | Links and focus rings against charcoal |
| Blood / hover / tint | `#b3122e` / `#960f26` / `#fbe9ec` | Blood-service and donor actions, and blood group labels |
| Go / green / tint | `#1c7448` / `#39a852` / `#e5f3eb` | Success text / non-text accents / success surfaces |
| Wait / tint | `#8a5200` / `#fbf0de` | Warning text / warning surfaces |
| Info tint | `#edf0f5` | Information surface with navy text |
| Error / tint | `#8a2e16` / `#fcece3` | General form errors / error surfaces |

Use charcoal text on the original orange fills. This gives 6.3:1 contrast at rest. Use white on blood red (6.9:1) and dark green for small text on the success tint. The stronger control edge stays visible on white fields. Write the status in words so color can reinforce meaning.

## Type and layout

| Role | At 360 px | At 1280 px |
| --- | --- | --- |
| Home title | Georgia bold 41/42 px | Georgia bold 79/80 px |
| Page title | Georgia bold 38/43 px | Georgia bold 56/63 px |
| Section title | Georgia bold 29/33 px | Georgia bold 38/43 px |
| Card title | Georgia bold 22/25 px | Georgia bold 25/28 px |
| Body and fields | Inter regular 16/25 px | Inter regular 16/25 px |
| Support and controls | Inter 15/23 px, 700 for labels and actions | Same |

Use Georgia and Inter with system fallbacks. The mockups use local Inter when available and the system sans otherwise, so they open offline without a font download. Use the 4, 8, 12, 16, 20, 24, 32, 40 and 56 px spacing steps for page rhythm. Start at one column with 18 px side gutters. At 650 px use up to three columns with 32 px outer gutters. Cap the shell at 1,144 px and prose at 68 characters. Use 8 px corners, 1 px borders, pill shapes for statuses and choices, and flat panels.

## Rules for implementation

- Keep the main action obvious. Pair it with lower-emphasis text links for the remaining choices.
- Keep Request Blood visible beside the mobile menu control. Close the drawer on Escape and return focus to Menu.
- Give every interactive element at least a 48 px touch height and a 3 px visible focus ring. Use real links for navigation and real buttons for actions.
- Keep each label visible. Connect hints and errors to their control. Use a short verb plus an ellipsis during loading, and keep an actionable error near the field or action.
- Put when, where and how to help before photos on a running campaign. Keep its URL stable when it ends and when results are published.
- Use local formats such as 14 December, 2:30 pm and 01012-345678. Make phone contacts tap-to-call. Explain who can see personal details beside the action that shares them.
- Keep photos out of critical paths. Reserve their space, use short alt text and lazy-load them below the first screen. The embedded WebP examples depict fictional scenes.
- The gray state labels are review annotations. On the live site render the current state only. Links to `/blood`, `/donate` and `/edit` mark live route handoffs. The volunteer form link is fictional.
