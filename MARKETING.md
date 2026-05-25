# autopilot, marketing copy

Drop-in copy grounded in what the skill actually does. Voice: crisp.

## Hook line (≤15 words)

> Hand it a vision, walk away, come back to clean commits and a review summary.

## Repo description (≤100 chars, for `gh repo edit --description`)

> Claude Code skill that ships a full production feature while you sleep. Plan, build, test, commit. No push.

## Tagline / sub-hook (≤80 chars)

> The autonomous engineer that respects your branch.

## Three value props

1. **Plans like an eng manager, ships like a senior IC.** Runs CEO + design + eng + DX review before writing a line, then TDD-builds against real services.
2. **Decides everything reversible. Stops on what isn't.** Logs every autonomous call. Halts only on four well-defined hard stops.
3. **Production bar, every run.** Adversarial break-it subagent, full prod-readiness gate, real tests, no playwright, no mocked integration tests.

## Versus alternatives

- **vs Devin / Aider / Cursor agents**: those edit in place during your session and ask when stuck. autopilot is designed for the case where you are not at the keyboard. Silent during the run, multi-channel ping on done or blocked.
- **vs background coding agents that push to a branch**: autopilot commits only to the current branch and never pushes. You always own the review-and-push moment.
- **vs vibe-coded autonomous agents**: no implicit decisions. Every fork in the road is in `DECISION_LOG.md` with reasoning and alternatives.

## Social blurbs

### X (≤280 chars)

> built a Claude Code skill that ships full features while you sleep.
>
> plans with /autoplan, parallel research subagents, TDD-builds against real services, attacks its own code, runs the full prod gate, commits atomically.
>
> never pushes. you review.
>
> github.com/sam-siavoshian/autopilot

### Show HN title (≤80 chars)

> Show HN: Autopilot, a Claude Code skill that ships a feature while you sleep

### Show HN body

> autopilot is a Claude Code skill I wrote because every autonomous coding agent I tried either skipped steps or stopped to ask. Both fail the case I actually care about: I am asleep or away for six hours and want a real reviewable diff when I come back.
>
> Contract:
> - Decide everything reversible. Log it. Keep going.
> - Halt only on four hard stops (vision conflict, missing creds, schema-breaking public contract, three failed root-cause attempts on the same bug).
> - Never push. The branch is the user's. Review is mandatory.
>
> Eight phases per run: bootstrap, /autoplan, parallel research subagents, /frontend-design, TDD build, adversarial break-it agent, full prod-readiness gate, atomic commits, multi-channel notify through your configured push and desktop channels.
>
> Real tests, real services. No Playwright. No mocked integration tests for services that are actually reachable.
>
> Everything it decided autonomously is in DECISION_LOG.md so you can disagree on the diff, not mid-flow.
>
> MIT. Skill, not a binary. Drop into ~/.claude/skills/ and type /autopilot.

## Show HN posting criteria (per make-it-shine rules)

- [x] Working: scripts tested, package validated.
- [x] Original: focuses on the "while you sleep" use case with a hard branch-local contract.
- [x] On-topic: builder tool, real users will care.
- [x] Ready for scrutiny: README grounded in actual code, no hallucinated features.

## Anti-slop checklist (already applied)

- No "Welcome to autopilot!"
- No badge salad.
- No emoji confetti.
- No em dashes.
- No "leverage", "robust", "comprehensive", "cutting-edge", "delve", "foster", "landscape".
- No begging for stars.
- Hook leads with the outcome ("come back to clean commits"), not the noun.
- Length matches content (1-page README).
