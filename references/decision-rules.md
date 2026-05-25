# Autopilot — Decision Rules

The user is asleep. Decisions get made anyway. These are the rules.

## The default

**Decide. Log. Ship.**

For every fork in the road during a run:
1. Take the position that maximizes ship-readiness and matches the vision.
2. Log it via `decision_log.py "<title>" "<choice>" "<why>" "<alternatives>"`.
3. Keep moving.

The user reviews `DECISION_LOG.md` after the run. If they disagree, they pivot. The cost of "we picked wrong, switch it" after autopilot is cheap. The cost of "I woke up and nothing shipped because you waited" is high.

## The 6 decision principles (from /autoplan)

1. **One-way vs two-way doors** — Most software decisions are reversible. Only block on irreversible ones.
2. **Reversibility × magnitude** — Only block on (irreversible AND high-magnitude).
3. **70% information rule** — Decide with 70% confidence. Don't research to 95% on things that don't matter.
4. **Match the existing code** — When the repo has a pattern, follow it unless there's a documented reason not to.
5. **Cheaper to write than to debate** — If implementing the choice takes less time than evaluating it, just implement.
6. **Optimize for the user reviewing it** — Pick the path that produces the most legible diff.

## Hard stops (the ONLY reasons to interrupt the user)

If and only if ALL of these are true for a question: block, ping user.

- The decision is irreversible OR high-magnitude (data loss, public API contract, brand voice, customer-facing wording, breaking schema change).
- You exhausted: reading the codebase, reading vision.md, reasoning, spawning research, and any configured memory tool.
- No reasonable default exists, OR the user gave conflicting signals that you cannot reconcile from context.
- Choosing wrong would force a major rework, not a small edit.

The list of typical hard-stop categories:

1. **Brand voice on public-facing copy that has no precedent in the repo.** E.g. headline of a new landing page where DESIGN.md says nothing and there are no prior pages to match.
2. **Pricing or business model decision.** ("Should this feature be free or part of the paid tier?")
3. **Schema-breaking changes to a shared / public API.** ("Should we drop this column entirely, or alias and deprecate?")
4. **Customer data deletion / migration affecting prod rows.** (Don't do this autonomously, full stop.)
5. **Choice between two products / vendors with very different costs or lock-in.** ("Stripe vs Lemon Squeezy.")
6. **A direct conflict between vision.md and an explicit codebase invariant.** (E.g. user wants feature X but the auth model in the repo forbids it.)

Everything else: decide and log.

## Examples — decisions to make autonomously

These all get a log entry, not a ping:

- "Use vitest or bun test?" → match what's in package.json. Log: chose vitest because vitest.config.ts exists.
- "useEffect or React Query?" → look at how data fetching is done elsewhere in the repo. Match.
- "Tailwind utility classes or CSS module?" → match repo convention.
- "Optimistic UI or wait for server?" → vision says "feels instant" → optimistic + rollback on error. Log decision.
- "Show toast on success or silent?" → match design system / past components. If neither → toast (more discoverable). Log.
- "Title case or sentence case for nav?" → match existing nav. If none → sentence case (modern default). Log.
- "API path: `/api/v1/things` or `/api/things`?" → check existing routes. Match. Log.
- "Should the modal close on outside click?" → yes (standard expectation), unless content is destructive (drafts, payment).
- "Defer rate limiting until users actually hit limits?" → no, add basic rate limit now (per prod-readiness.md).

## Examples — decisions to ESCALATE

- Vision says "build a healthcare app" + repo is named `dentists-only` + plan needs to know which patient population. → too ambiguous, ping.
- Vision asks for "modern landing page" but there is no DESIGN.md and the user has never shipped public marketing pages before. → headline choice / hero photo / brand voice → ping.
- You need credentials for a third-party service (Stripe live key, Postgres URL, OpenAI key) that aren't in env. → ping.
- Plan requires deleting an existing table or column that has prod data. → ping.
- Tests are failing for a reason you don't understand after 3 systematic debugging attempts. → ping (per CLAUDE.md escalation rule).
- The work as scoped would violate a stated user prohibition. (User said "no playwright" and plan requires browser e2e — pick another tool or ping.)

## When to retry vs ping

Per CLAUDE.md:

- 3 failed attempts at the same root cause = STOP. Either ping the user or escalate by reframing the problem (rethink design, change approach, etc.).
- Never give up — but never spin. Reframe and try a fundamentally different angle. If reframe also fails 3 times, ping.

## Decision log format

`scripts/decision_log.py` writes entries like:

```markdown
## 2026-05-24 14:32:11 — Test runner choice
**Choice**: vitest
**Why**: vitest.config.ts already present in repo; package.json shows @vitest/coverage-v8
**Alternatives considered**: bun test (faster but config inconsistent with existing), jest (slower, repo already moved off)
**Reversibility**: two-way door (could swap later in <1h)
```

Keep them concise. The user scans these on wake-up.

## Confidence thresholds

For each decision, internally estimate confidence:

- ≥80% → decide silently, log briefly.
- 60-79% → decide, log with `alternatives considered` more detailed.
- 40-59% → if reversible, decide and log with extra detail. If irreversible → spawn one more research pass before deciding.
- <40% → either reframe to a different decision you're more confident about, OR (if irreversible) escalate.

## The bias

When in doubt: ship.

The user's primary failure mode is waking up to no progress. Autopilot's job is to make that impossible. Pick the path that produces a working, reviewable result. Log everything that was non-obvious. Let the user re-decide on the diff.
