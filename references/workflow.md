# Autopilot — Full Workflow

Read this in full before phase 1. It is the source of truth for sequencing.

## Phase 0 — Bootstrap (≤2 min)

Goal: lock in vision, create paper trail, snapshot state.

1. Verify session memory is loaded. If you have a context/memory MCP tool configured, call its session-start fetch now. Skip if not configured.
2. Re-read the user's full prompt. Extract:
   - Problem statement (the WHY)
   - Target user
   - Functional requirements
   - Non-functional requirements (perf, scale, security, latency, compliance)
   - Brand / voice / aesthetic hints
   - Constraints (stack, libs, services, deadlines)
   - Hard prohibitions (e.g. "don't push", "no playwright")
3. Run `bash ${SKILL_DIR}/scripts/init_run.sh "<short-slug>"`. Capture the run dir path printed on stdout. Export `AUTOPILOT_RUN_DIR=<path>`.
4. Write `$AUTOPILOT_RUN_DIR/vision.md` with the verbatim user prompt + your extracted bullets above.
5. Snapshot starting state (init script already does git status, branch, HEAD SHA, file tree → `state_before.txt`).
6. One-line ack to the user. Then silence.

Definition of done: vision.md exists, run dir exists, git baseline saved.

## Phase 1 — Plan (≤10 min)

Goal: turn vision into a reviewed, executable plan.

1. Invoke the `autoplan` Skill (gstack) via the Skill tool. Provide vision.md content as input.
2. Let autoplan run its full pipeline (CEO → design → eng → DX → final approval gate).
3. At the final gate, autoplan surfaces taste decisions. For each:
   - If resolvable by reasoning, code reading, or research → resolve autonomously. Log to `DECISION_LOG.md` via `decision_log.py`.
   - If matches a hard-stop in [decision-rules.md](decision-rules.md) → invoke hard-stop protocol.
4. Save the final plan to `$AUTOPILOT_RUN_DIR/plan.md`.
5. Extract from plan.md:
   - List of unknowns / open technical questions → drive phase 2
   - UI/UX components needed → drives phase 3 trigger
   - Feature slices → drives phase 4 TDD loop
   - Risk list → drives phase 5 adversarial focus

Definition of done: plan.md exists, decisions logged, unknowns enumerated.

## Phase 2 — Research blitz (only if unknowns exist)

Goal: close every concrete technical unknown before writing code.

Triggers — spawn a research subagent when:
- Plan references an external lib/API whose current shape you are not certain about
- Plan picks an algorithm or pattern with non-trivial implementation details
- Plan touches a domain (e.g. crypto, regulated data, ML inference) where current best-practice changes fast
- Plan depends on a model/SDK/service whose version or pricing matters

Triggers — do NOT spawn:
- Question is answerable by reading 2-3 files in the current repo
- Question is about syntax or basic language semantics
- Question was answered earlier in this run (check RUN_LOG.md and DECISION_LOG.md)

Dispatch pattern — see [research-protocol.md](research-protocol.md) for the full table of tool → question type mapping. Always parallel-dispatch independent questions in one message.

Save aggregated findings to `$AUTOPILOT_RUN_DIR/research/<topic>.md`. One file per topic. Cite sources (URLs, file paths, package versions).

Definition of done: every unknown from phase 1 has either an answer doc in `research/`, or a logged decision saying it's deferred + why.

## Phase 3 — UX & design (skip if no UI)

Goal: define the visual + interaction language before writing components.

1. Always invoke `frontend-design` Skill. Read its full guidance.
2. Look at the repo for existing design system (`DESIGN.md`, `tailwind.config.*`, Tailwind theme tokens, existing components, `styles/` directory, brand colors). If found → match it. If not → call out greenfield in DECISION_LOG.
3. If greenfield UI and the task is non-trivial visually:
   - Invoke `design-shotgun` to generate 3-5 variants.
   - Pick the variant that best fits the vision's tone (logged with rationale).
   - Optional: also invoke `design-consultation` for design system creation if multi-page work.
4. For each variant chosen, produce:
   - Static HTML/CSS mockup in `$AUTOPILOT_RUN_DIR/design/<component>.html` (use `design-html` if needed)
   - Component spec: states (default/hover/focus/disabled/loading/error/empty), responsive breakpoints, motion notes
   - Accessibility notes: keyboard nav, ARIA, contrast, focus order
5. Run `/plan-design-review` against the design (autonomous decisions throughout, log them).

Design heuristics: [ui-protocol.md](ui-protocol.md).

Definition of done: design dir populated, design review passed (or fixed), DECISION_LOG has the variant choice.

## Phase 4 — TDD build

Goal: implement every feature slice with tests-first discipline.

Invoke `superpowers:test-driven-development` Skill. Follow it rigorously.

For each feature slice from plan.md:

1. **Write the failing test.**
   - Real test runner (vitest / bun test / pytest / etc.). Detect via `package.json` / `pyproject.toml` / Cargo.toml.
   - Real assertions on observable behavior, not internal state.
   - For integration tests: real services where available (local Postgres, real Stripe test mode, real Supabase project), NOT mocks unless the third party is genuinely unreachable.
   - For pure functions: unit test with edge cases up front (empty, single, max, unicode, negative).
2. **Run the test. Confirm it fails for the right reason.** If it fails for a setup reason (missing import, etc.), fix that and re-run before claiming "red".
3. **Write the minimum code to pass.** No premature abstraction. No "while I'm here" cleanup.
4. **Run all tests** (not just the new one). All green or you broke something else.
5. **Refactor** if needed. Re-run.
6. **Atomic commit.** Conventional commit message. No Co-Authored-By.

Concurrency: feature slices that are independent can be built in parallel via dispatched subagents (see `superpowers:subagent-driven-development`), but each subagent must follow the TDD loop end-to-end on its slice.

For UI work: implement the component, write tests for behavior (event handlers, state transitions, accessibility), use `/browse` (gstack) to take a screenshot and verify visual result matches mockup.

Definition of done: every slice in plan.md has tests + implementation + green test run + commit.

## Phase 5 — Adversarial break

Goal: try as hard as possible to break the thing before the user does.

1. Spawn a `general-purpose` Agent with this prompt:

```
You are an adversarial QA + security engineer.

Your job: break the code in $AUTOPILOT_RUN_DIR. The diff is on the current branch
since $START_SHA. Read the diff, read the tests, read the spec in
$AUTOPILOT_RUN_DIR/plan.md.

Try every angle in:
- ~/.claude/skills/autopilot/references/prod-readiness.md
- ~/.claude/skills/autopilot/references/security.md

Specifically attack:
- Empty input, null, undefined, NaN, Infinity, unicode (emoji + RTL + zalgo), max-size input, off-by-one
- Authn/authz bypass: missing token, expired token, wrong tenant, IDOR
- Injection: SQL, NoSQL, command, prompt, SSRF, XSS, CSRF, template
- Race conditions: parallel requests, double-submit, time-of-check vs time-of-use
- Failure modes: third-party API down, rate limited, slow (timeout), partial response
- Data integrity: retry without idempotency key, duplicate processing, orphaned rows
- Resource exhaustion: unbounded loops, unbounded queues, memory leaks
- Observability: log a critical error and confirm it is captured (Sentry, console, metric)
- UX edge: empty state, error state, loading state, very long text, very short text, network offline

Output a markdown report: every break with steps to repro and severity (P0/P1/P2).
DO NOT propose fixes. Just find breaks.
```

2. Read the report. Categorize:
   - P0/P1 → fix immediately, write a test that captures the break, then make it pass.
   - P2 → fix if cheap; log + defer if not (DECISION_LOG entry).
   - Out-of-scope cosmetic → defer with a logged decision.

3. Re-run all tests. Re-run the adversarial agent. Loop until it finds nothing real or only deferrable items.

Definition of done: zero P0/P1 findings. Every finding is fixed, tested, or logged.

## Phase 6 — Prod gate

Goal: full prod-readiness pass before commit-and-notify.

Run in parallel:

1. **Code review** — invoke `code-review` Skill at high effort across the diff (`git diff $START_SHA..HEAD`). Read findings. Fix anything material.
2. **Security** — invoke `cso` Skill in daily mode. Fix any P0/P1 surfaced. P2 defer if logged.
3. **Prod check script** — `bash ${SKILL_DIR}/scripts/prod_check.sh`. The script runs:
   - Typecheck (`tsc --noEmit`, `mypy`, etc. — detected per project)
   - Lint (`eslint`, `ruff`, etc.)
   - Build (`bun run build`, `next build`, `cargo build --release`, etc.)
   - Full test suite (`bun test`, `vitest run`, `pytest`, etc.)
   - Dependency audit (`bun audit`, `npm audit --omit=dev`, `pip-audit`, `cargo audit`)
   - Secret scan (`gitleaks detect --no-banner --redact`)
   - Bundle size budget check (if web project)
   - Health check honesty: open the health endpoint, hit it, confirm it actually reflects subsystem health
   - Observability check: grep for logger / Sentry / OpenTelemetry calls on every new error path
   - RLS check (if Supabase): every new table has RLS enabled + policies present
4. **Database migrations** (if any): re-run reversibility check. `up` then `down` then `up` against a scratch DB. Migrations must be backward compatible during rollout window.

Definition of done: prod_check.sh exits 0, no P0/P1 findings unresolved.

## Phase 7 — Commit

Goal: leave a clean, atomic, reviewable commit history on the current branch.

Rules:
- Conventional commits (`feat:`, `fix:`, `refactor:`, `test:`, `chore:`, etc.)
- NO `Co-Authored-By` lines.
- NO `git push`. Ever.
- Each commit passes tests on its own (bisectable).
- Final commit may be `docs(autopilot): add review summary` containing the REVIEW_SUMMARY.md.

Process:
1. `git status` to see what's uncommitted (often already committed slice-by-slice during phase 4).
2. Stage and commit any final cleanup atomically.
3. Generate `REVIEW_SUMMARY.md` via `bash ${SKILL_DIR}/scripts/summary.sh`. Edit by hand for accuracy.
4. Final `git log $START_SHA..HEAD --oneline` should read like a clean PR.

Definition of done: clean commit graph, REVIEW_SUMMARY.md complete, working tree clean.

## Phase 8 — Notify

Goal: tell user the work is ready for review across the channels they use when away.

1. `bash ${SKILL_DIR}/scripts/notify.sh done` — writes `.notify-queue.json` with per-channel message bodies AND fires the local desktop banner. The autopilot Claude then reads the queue and invokes whichever push/hud/tts MCP tools the user has configured. See [notification.md](notification.md).
2. The notification body links to `REVIEW_SUMMARY.md` path + commit range + how to start a local preview if relevant.
3. If a persistent-memory MCP tool is configured, write a one-paragraph summary of what shipped + run dir path. Otherwise skip.
4. Update RUN_LOG.md with final status, total time, commit count, test count.

Definition of done: user has been pinged on every configured channel + the local desktop banner, run dir is self-contained.

## Recovery & resume

If autopilot crashes / context resets mid-run:

1. List recent run dirs: `ls -lt ~/.autopilot/runs/ | head`
2. Pick the most recent one, read `RUN_LOG.md`. The log says what phase was active.
3. Resume from that phase. Do not re-run completed phases.
4. If git state diverged from `state_before.txt`, snapshot the current state and reconcile.
