# Autopilot — Security Checklist

Default posture: paranoid. The user ships to real users daily. Security holes cost real money and trust.

## Threat-model in 60 seconds

For every change, ask:

1. Who can call this code path?
2. What's the worst they could do if they had bad intent?
3. What's the worst they could do by accident (fat-finger, replay)?
4. What inputs reach this code, and is each one validated at the boundary?
5. What does this code emit (logs, responses, side effects) and could any of it leak data?

If you can't answer any of the above in one sentence, dig until you can.

## OWASP Top 10 — autopilot one-liners

| Risk | Autopilot rule |
|------|---------------|
| Broken access control | Every protected endpoint checks BOTH authn AND authz against the specific resource. Tested with wrong-tenant call. |
| Cryptographic failures | Use the platform default (bcrypt/argon2 for passwords, AES-GCM via library for at-rest, TLS for transit). No custom crypto. |
| Injection | Parameterized queries only. ORMs ✓. String concat ✗. Same for shell, NoSQL, LDAP, XPath. |
| Insecure design | Threat-model written above. Capability tokens > role strings where applicable. |
| Security misconfiguration | Headers (CSP, HSTS, X-Content-Type, Referrer-Policy). Default-deny CORS. Production env separate from dev. |
| Vulnerable & outdated components | `bun audit` / `pip-audit` / `cargo audit` returns clean for high/critical. |
| Identification & authn failures | Strong password reqs, rate limit on login, 2FA support if applicable, secure session storage (HttpOnly + Secure + SameSite). |
| Software & data integrity | Verify webhook signatures (Stripe, GitHub, etc.). Verify package install with lockfile. |
| Logging & monitoring failures | Log auth failures, authz failures, admin actions. Alert on burst patterns. No PII in logs. |
| SSRF | Outbound URLs from user input validated against allowlist or block private IP ranges (10.*, 172.16-31.*, 192.168.*, 169.254.*). |

## Required checks per change type

### New HTTP endpoint

- [ ] Authn middleware verifies a valid session/token.
- [ ] Authz check is RESOURCE-SCOPED, not role-only ("can user X access record Y?", not "is user X an admin?").
- [ ] Inputs validated at the boundary (zod, pydantic, joi, etc.). Reject extras.
- [ ] Rate limited (per IP and per user).
- [ ] Errors do not leak internal IDs, stack traces, or table names.
- [ ] Logs include trace_id, user_id (if known), and the endpoint name. NOT request bodies if they may contain secrets.
- [ ] Test case: call as wrong user → 403. Call without auth → 401. Call with malformed payload → 400 with safe message.
- [ ] CSRF check if state-changing AND cookie-based session.

### New form / mutation

- [ ] Server-side validation matches client-side validation. Never trust the client.
- [ ] CSRF token (if cookie session) OR proper SameSite + same-origin.
- [ ] Idempotency key supported on retries for non-idempotent mutations (payments, sends).
- [ ] Output of submitted data is escaped when rendered back to any user.

### New DB query

- [ ] Parameterized. No string concat.
- [ ] Filters by tenant/owner explicitly, not just by primary key.
- [ ] RLS policy in place if Supabase / Postgres-with-RLS. Test with two different user contexts.
- [ ] Indexed for the access pattern. `EXPLAIN` to verify.
- [ ] No `SELECT *` returning sensitive columns to an unintended audience.

### New outbound call

- [ ] Timeout set (default 10s, never infinite).
- [ ] Retry with backoff for transient errors only.
- [ ] If URL comes from user input → SSRF guard (allowlist or block private ranges).
- [ ] If response is parsed → handle malformed/oversized response gracefully.
- [ ] API key from env, not hardcoded. Loaded at boot, validated, fail fast on missing.

### New file upload

- [ ] Size limit enforced server-side (NOT just client-side).
- [ ] Content-type validated by header AND by sniffing first bytes.
- [ ] Stored outside the web root, or behind a signed-URL service.
- [ ] Filename sanitized (no `../`, no null bytes, no shell metacharacters).
- [ ] If served back: served with explicit Content-Type, `Content-Disposition: attachment` for non-renderable types.
- [ ] Antivirus / safety check if applicable (Cloudmersive, ClamAV, etc.) — or document the deferral.

### New auth flow

- [ ] Tokens stored HttpOnly + Secure + SameSite=Lax (cookies) OR not at all in localStorage.
- [ ] Refresh token rotation on use.
- [ ] Logout actually invalidates server-side (don't trust client to drop the token).
- [ ] Password reset token: single-use, time-limited, sent over secure channel.
- [ ] Account lockout / progressive delay on brute force.

### New AI / LLM integration

- [ ] Prompt injection mitigations: don't blindly execute model output that hits tools / DB / shell.
- [ ] User-controlled input is clearly delimited in the prompt.
- [ ] Output is validated before being persisted or rendered.
- [ ] Tokens / API keys not leaked in errors or logs.
- [ ] Cost cap per user (rate limit on expensive endpoints).

### New env var / secret

- [ ] Documented in `.env.example` (with placeholder, not real value).
- [ ] Validated at boot (fail fast on missing).
- [ ] Different value in prod vs staging vs dev (verify, don't assume).
- [ ] If deployed (Cloud Run, Vercel, etc.): confirmed the secret is actually deployed AND works at runtime. Not just "we set it in the dashboard."

## Adversarial test cases to write

For each new code path, write at least these test cases:

1. **Auth missing** → 401.
2. **Auth valid but wrong tenant** → 403.
3. **Input boundary**: empty, max-len+1, null, undefined, NaN, Infinity, control chars.
4. **Injection payload**: SQL meta-chars, HTML/JS script tags, path traversal `../`, template expressions like `{{...}}`, env-var interpolation patterns.
5. **Unicode**: emoji, RTL override (U+202E), zalgo, mixed scripts (homograph attacks for usernames/domains).
6. **Replay**: same idempotent request twice — same end state; same non-idempotent request twice with same idempotency key — single side effect.
7. **Race**: two concurrent requests against same resource → no corrupted state.
8. **Resource exhaustion**: 10MB request body, 10k items in array, deeply nested JSON.

## Things that ARE prohibited

- Hardcoding any secret in code (search the diff before commit for telltale prefixes like `sk-`, `pk_`, `aws_`, words `secret`, `token`, `password`, `key`).
- Logging the full request body on a route that could carry secrets.
- Catching all exceptions broadly and swallowing them.
- Dynamic code execution against user-supplied strings. Dynamic require/import of user-supplied paths.
- Disabling CSP / CORS / TLS verification without a documented + reviewed reason.

## Secret scan before commit

`scripts/prod_check.sh` runs `gitleaks` automatically. If it flags anything → fix the leak, rotate the secret if it ever existed, then commit.
