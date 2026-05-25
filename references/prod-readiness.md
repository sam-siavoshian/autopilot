# Autopilot — Prod Readiness Checklist

Distilled from CLAUDE.md. Every item is a pass/fail gate. No green-washing.

## 1. Correctness & testing

- [ ] Every new code path has at least one test that would FAIL without it.
- [ ] Unit tests cover happy path + 5+ edge cases per function (empty, max, unicode, null, concurrent).
- [ ] Integration tests hit REAL services (Postgres, Supabase, Stripe test mode, etc.). No mocks unless the third party is genuinely unreachable.
- [ ] Concurrency tested: parallel requests against shared state, race conditions surfaced and handled.
- [ ] Failure modes tested: third-party down, rate-limited, slow, malformed response.
- [ ] No `it.only` / `describe.skip` / dead code paths.
- [ ] Coverage ≥ target (100% statement, 90% branch).

## 2. Resilience & background jobs

If the work includes any cron / background worker / queue consumer:

- [ ] Idempotent: replaying the same input twice produces the same end state.
- [ ] Resumable: if killed mid-run, next run picks up where it left off (checkpointed state).
- [ ] Overlap-safe: if the previous run is still going when the next one fires, behavior is well-defined (lock, skip, or queue).
- [ ] Failure alerts: on N consecutive failures, sentry/log/page (don't fail silently for 2 hours).
- [ ] Health endpoint reports REAL liveness, not just process-up.
- [ ] No unbounded queues / caches / loops that can OOM.

If the work is a foreground request handler:

- [ ] Timeouts on every outbound call.
- [ ] Retries with jittered backoff for transient errors only (NOT for 4xx).
- [ ] Graceful degradation: non-critical subsystem failure does not nuke the core product.

## 3. Scale & performance

- [ ] DB queries: no N+1. Use `EXPLAIN` on the slowest query if uncertain.
- [ ] Indexes: every new query path has the index it needs. Run `EXPLAIN` to verify.
- [ ] Connection pool size set explicitly. No "let the framework decide."
- [ ] RLS (if Supabase / Postgres with row security): policies on every new table, tested via integration test with two different users.
- [ ] Pagination on every list endpoint that could return >100 rows.
- [ ] Latency budget: p95 documented in REVIEW_SUMMARY.md. Hit it under realistic load.
- [ ] Memory: no obvious leaks. Long-running workers tested for >1h stability if the change affects them.

## 4. Security

- [ ] Authn: every protected endpoint verifies a token or session.
- [ ] Authz: every protected endpoint verifies the caller can access THIS resource (not just any).
- [ ] No IDOR: object IDs from the request are verified against the caller's tenant.
- [ ] Injection: parameterized queries everywhere. No string-concatenated SQL.
- [ ] SSRF: outbound URLs from user input are validated against an allowlist.
- [ ] XSS: output escaping verified for every user-controlled string rendered.
- [ ] CSRF: state-changing endpoints have a token or are POST-only with same-origin checks.
- [ ] Secrets: no hardcoded keys. Env vars validated at boot (fail fast on missing).
- [ ] Secrets prod vs staging: confirmed different. Test secrets never reach prod env.
- [ ] If deploying to Google Cloud Run / Vercel / Render: secret actually deployed AND verified to work at runtime, not just "we set the env var."
- [ ] Dependencies: `bun audit` / `pip-audit` / `cargo audit` / `npm audit --omit=dev` returns 0 high or critical.
- [ ] New dependency justification logged (why this lib, what the alternatives were, license check).
- [ ] CSP / HSTS / security headers present if web project.
- [ ] Logs do not contain PII, tokens, passwords, or secrets.

## 5. Observability

- [ ] Structured logging on every new error path. Log line includes: trace_id (or request_id), user_id, error name, sanitized context.
- [ ] Sentry (or equivalent) captures every uncaught exception. New error paths verified by triggering and confirming a Sentry event arrives.
- [ ] Metrics: counter for new endpoint hits, histogram for latency, gauge for queue depth if applicable.
- [ ] Tracing: spans on async boundaries (outbound HTTP, DB query, queue publish/consume).
- [ ] Health checks: `/healthz` or equivalent reflects REAL subsystem health, not just process-up.
- [ ] Alerts: critical paths have a documented alert (Slack, PagerDuty, telegram). At minimum: error rate alert.

## 6. User-facing failure UX

- [ ] No stack traces in responses to users.
- [ ] No leaked internal IDs / table names / file paths in errors.
- [ ] Error messages are actionable: "What happened, why, what to do next."
- [ ] Loading state, error state, empty state explicitly designed and rendered.
- [ ] Network offline / slow detected and surfaced gracefully where it matters.

## 7. Data safety

- [ ] Migrations reversible (`up` then `down` then `up` against scratch DB).
- [ ] Backward-compatible during rollout window (no `ALTER COLUMN DROP NOT NULL` without backfill).
- [ ] Backups verified to be running on touched tables.
- [ ] PII fields documented and handled per data classification.
- [ ] Idempotent retries: same input twice produces same end state.
- [ ] Soft delete vs hard delete decided and documented.

## 8. Cost & resources

- [ ] No unbounded resource consumption (memory, queue depth, log volume).
- [ ] Memory/CPU caps set on new containers / serverless functions.
- [ ] Token costs estimated for LLM-using features. Caching applied where possible (prompt caching for Anthropic SDK).
- [ ] Bundle size budget: if new web code, check `next build` output. Document delta in REVIEW_SUMMARY.md.

## 9. Cleanliness

- [ ] No half-shipped state. Every feature flag either flipped on (and tested on) or removed.
- [ ] No dead code. No commented-out implementations.
- [ ] No "TODO" left that should have been done in this run.
- [ ] No backwards-compat shims for code paths that no longer exist.
- [ ] File names match what they contain.

## 10. Rollback

- [ ] Can we revert? `git revert HEAD` produces a working tree.
- [ ] DB migrations reversible.
- [ ] Feature gated by env var or flag where the change is risky.
- [ ] Rollback runbook noted in REVIEW_SUMMARY.md for non-trivial changes.

## Final question

> "If we deployed this to 100% of real users right now, what would break first?"

If you can answer "nothing meaningful" with evidence — ship it. If you can't, fix the unknown before notifying the user.

Anything not green in this list goes into REVIEW_SUMMARY.md under "Open items" with a one-line rationale. Don't soften. Don't bury.
