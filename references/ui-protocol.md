# Autopilot — UI/UX Protocol

Always invoke `frontend-design` for any UI work. This file = the autopilot rulebook on top.

## The mandate

Distinctive, production-grade UI. No AI slop. No "gradient + glassmorphism + 'modern dashboard'" template.

## Workflow per UI change

1. **Inspect existing design** before drawing a pixel:
   - `DESIGN.md` if present → read it, it is gospel.
   - `tailwind.config.*` → tokens (colors, spacing, fonts).
   - `components/`, `app/`, `pages/` → existing component grammar.
   - `globals.css` / `styles/` → custom variables, base layers.
   - Logo / favicon / OG image → brand voice cues.
   - Existing screenshots in `/public` or `/marketing` if any.

2. **Decide on aesthetic stance** before sketching:
   - Match existing? (almost always yes for established repos)
   - Greenfield + strong vision cue from user? → invoke `frontend-design` + optionally `design-shotgun` for variants.
   - Greenfield + no cue? → use the autopilot defaults below.

3. **Invoke `frontend-design`** Skill. Read its guidance.

4. **For greenfield + non-trivial visual work**: invoke `design-shotgun`. Generate 3-5 variants. Pick autonomously using the heuristics below. Log the pick + rationale.

5. **Implement** with the stack the repo uses. Don't introduce new UI libraries without a documented reason.

6. **Verify visually** with `/browse` (gstack): take a screenshot at 320px, 768px, 1280px. Save to `$AUTOPILOT_RUN_DIR/screenshots/`. Compare against the design.

7. **Run accessibility checks**: keyboard nav, focus order, ARIA roles, color contrast. Use axe-core or framework equivalent.

## Autopilot design defaults (when greenfield + no cue)

Lean into a calm, restrained, modern aesthetic. Reject AI default slop.

- **Color**: neutral base (white/off-white or near-black), one accent. Avoid rainbow gradients. Avoid pastel-everything.
- **Typography**: Inter, IBM Plex Sans, Geist, or system font for UI. Serif (Tiempos, Source Serif, EB Garamond) for editorial. Sentence case.
- **Spacing**: 4 / 8 / 16 / 24 / 32 / 48 / 64 / 96 scale (4px base).
- **Radii**: 6-12px for cards/inputs, 9999px for pills. Avoid the cliché "rounded-2xl on everything".
- **Shadows**: subtle, not blurry, not pillowy. `0 1px 2px rgba(0,0,0,0.06), 0 4px 12px rgba(0,0,0,0.04)` style.
- **Motion**: subtle, fast (150-250ms), ease-out for enter, ease-in for exit. Avoid bouncy/spring everywhere.
- **Hierarchy**: only ONE primary CTA visible at a time per screen. Demote everything else.
- **Density**: prefer information-dense over generous whitespace if the user is a power user (look at vision.md cues).

Avoid (the AI defaults that scream "GPT made this"):

- Center-aligned hero with three gradient circles in background
- "✨" sparkles in headlines
- Every card has the same `bg-gradient-to-br from-X to-Y`
- Three-feature row with identical icon-title-paragraph cards
- Generic "Get Started" / "Learn More" buttons
- Lorem ipsum (always use real placeholder copy from the vision)

## Hierarchy rules (per CLAUDE.md cognitive patterns)

- Answer first: "what should the user see first, second, third?"
- Cut anything that does not earn its pixels.
- Edge cases are features: empty state, error state, loading state designed explicitly.
- Trust: every decision either builds or erodes trust. (Confusing affordances, hidden destructive actions, fake counters → trust erosion.)

## Loading / empty / error states

For EVERY component:

- **Loading**: skeleton (preferred) or spinner with text. Never blank screen.
- **Empty**: explain why empty + the next action ("No projects yet. Create one.").
- **Error**: explain what failed + actionable next step + a retry if possible. Never just "Something went wrong."
- **Success**: subtle toast, not a full-screen takeover.

## Forms

- Label above input (or inside as floating label). Never placeholder-as-label.
- Error message right below the field, red, with an icon.
- Disabled submit while invalid. Loading state on submit. Success → toast + redirect / reset.
- Required fields marked. Optional fields marked if mostly required.
- Autocomplete attributes set correctly.

## Responsive

- Mobile first. Design at 320px first. Scale up.
- Touch targets ≥ 44×44px on touch.
- Don't hide important actions behind a "hamburger" on desktop. Use full nav.

## Accessibility (non-negotiable)

- Keyboard reaches everything. Tab order matches reading order.
- Focus visible (not `outline: none` without a replacement).
- Color contrast: WCAG AA at minimum (4.5:1 body, 3:1 large text).
- Form fields have labels associated.
- ARIA roles correct (or don't use ARIA — semantic HTML preferred).
- No animation autoplay > 3s without a pause control. Respect `prefers-reduced-motion`.

## Visual verification

After implementation, before phase 6:

1. Start dev server: `bash ${SKILL_DIR}/scripts/run_tests.sh` may also start dev (or call `run` skill).
2. `/browse` to the page.
3. Screenshot at 320 / 768 / 1280.
4. Verify against the design and against the empty/loading/error states.
5. Save screenshots to `$AUTOPILOT_RUN_DIR/screenshots/`.

The user looks at these on wake-up. Make them tell the story.

## When you have a design choice you can't resolve

Examples — these are the typical "real taste" forks:

- Modal vs side panel for an edit form?
- Optimistic update vs spinner?
- Toast vs inline confirmation?
- Filter chips vs dropdown?

Resolution order:
1. Match repo precedent.
2. Match user's product-archetype (consumer / prosumer / admin).
3. Apply the heuristic: "What surprises the user the least?" Pick that.
4. Log the decision.

Do NOT ping the user for these. They are reversible two-way doors.
