# Autopilot — Testing Standards

Real tests. Real assertions. Real services. Zero theater.

## Banned

- **Playwright.** Don't even try. User said it won't work on this setup.
- **100% mocked integration tests.** A green mock-test means nothing — the prior incident proved this. Integration tests hit a real database / real Stripe test mode / real Supabase project.
- **Snapshot tests as the only assertion.** Snapshots only catch regressions you didn't ask for. Add real assertions on observable behavior.
- **`describe.skip` / `it.only` left in.** Final test run must run every test.
- **"It compiles" as a test.** Compile = build step, not a test.
- **Tests that test the framework, not your code.** E.g. asserting React rendered a div.

## Allowed and preferred

| Stack | Unit | Integration | Notes |
|-------|------|-------------|-------|
| Node / Bun | `vitest`, `bun test`, `jest` | `vitest` + real services via testcontainers / docker-compose | Bun test is fastest |
| Python | `pytest` | `pytest` + real services | Use `pytest-asyncio` for async |
| Rust | built-in `cargo test` | `cargo test` with feature flags | |
| Go | built-in `go test` | `go test ./...` | Use `httptest.Server` for HTTP |
| Swift | XCTest | XCTest + real services | |

For browser/UI verification: use `/browse` (gstack) to take screenshots and assert page state. That is verification, not the test suite.

## Test pyramid for autopilot

1. **Unit (60%)** — pure functions, helpers, reducers, validators, parsers. Fast (<10ms each).
2. **Integration (35%)** — feature slices against real services. Slower (50ms–2s each). E.g. real DB, real auth, real Stripe test mode.
3. **End-to-end behavior (5%)** — full user flow via API calls or HTTP requests. Slowest. Few cases, high-leverage.

If a feature involves a database: integration test MUST run against a real Postgres (local container or test project). Mocking the DB is forbidden for autopilot work.

## Required cases per feature

For every new function / endpoint / component:

- **Happy path** — typical input, expected output.
- **Empty / null / undefined / zero** — boundary case at minimum.
- **Max input** — large input, long strings, many items, deep nesting.
- **Unicode** — emoji, RTL (Hebrew/Arabic), zalgo, surrogate pairs.
- **Concurrency** — if it touches shared state, parallel calls. Use `Promise.all` × N or thread pools.
- **Failure modes** — third party returns 500, returns slow, returns malformed, times out.
- **Authz** — endpoint called by wrong tenant, wrong role, no token, expired token, malformed token.
- **Idempotency** — same call twice produces same result (or correct duplicate-error).
- **Persistence** — write then read back, verify shape and constraints honored.

For UI components add:
- **States** — default, hover, focus, disabled, loading, error, empty.
- **Keyboard nav** — Tab order, Enter/Space activation, Escape close, arrow nav for lists.
- **Accessibility** — ARIA roles present, color contrast checks (axe-core).
- **Responsive** — render at 320px, 768px, 1280px, verify layout.

## Real services setup

- **Postgres** — docker-compose with a fresh test DB per run, or test-isolated schema. Migrations applied before tests.
- **Supabase** — use a dedicated test project. Real RLS policies tested by impersonating different users.
- **Stripe** — `stripe-mock` is fine for unit, but at least one integration test hits real Stripe TEST mode keys.
- **Auth providers** — use their test/sandbox mode. Don't mock token validation.
- **Email** — Mailtrap or a sink. Don't fire to real inboxes.
- **Webhooks** — use `stripe trigger` / equivalent, or a fixture-replay harness.

## Coverage target

100% statement coverage IS the goal per CLAUDE.md. Branch coverage > 90%. Use the framework's coverage tool:

- `vitest run --coverage`
- `bun test --coverage`
- `pytest --cov=. --cov-report=term-missing`

Uncovered branches → either write the test or log a decision explaining why the branch is unreachable.

## How to run

Autopilot script `scripts/run_tests.sh` auto-detects the runner:
1. Look for `vitest.config.*` → `bunx vitest run --coverage`
2. Look for `bun test` in package.json → `bun test --coverage`
3. Look for `jest.config.*` → `bunx jest --coverage`
4. Look for `pyproject.toml` with pytest dep → `uv run pytest --cov`
5. Look for `Cargo.toml` → `cargo test --all-features`
6. Look for `go.mod` → `go test -race -cover ./...`

If none detected → autopilot SETS UP the test runner before writing the first test. Vitest for Node/Bun by default. Pytest for Python. No code lands without tests.

## Flake policy

- Test flakes are bugs, not facts of life.
- If a test fails intermittently → investigate root cause. Common causes: shared state, timing assumptions, real-clock vs fake-clock, parallel writes to same DB row.
- DO NOT mark flaky and move on. Fix or remove.

## Performance tests

For latency-sensitive features:
- Write a perf assertion: `expect(p95(latencies)).toBeLessThan(200)`
- Use a real load pattern. 100 sequential requests is not a load test. Use `autocannon` / `wrk` / `k6` / `locust` for >100 concurrent.

## Security tests

Embedded in unit/integration tests:
- Authz: write a test that calls the endpoint as the WRONG user and expects 403.
- Injection: write a test that sends `'; DROP TABLE users; --` and expects safe handling.
- XSS: write a test that submits `<script>` and expects escaped output.
- Path traversal: write a test for `../../etc/passwd` style paths and expects rejection.

See `references/security.md` for the full list of cases.

## What "tests pass" means

- Exit code 0
- 0 skipped tests (unless documented + linked to an open issue)
- Coverage at target
- No `console.error` / unhandled promise rejection during the run
- Build still succeeds after tests (no test pollution)
