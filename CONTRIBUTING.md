# Contributing to autopilot

Thanks for considering a contribution. autopilot has a tight contract. Patches that respect it land fast. Patches that break it get pushback.

## The contract

These are non-negotiable. If your change weakens any of them, propose it as an issue first and we will talk it through before code.

1. The branch is never pushed by the skill.
2. No co-authored commits.
3. No Playwright. No mocked integration tests for services that are actually reachable.
4. Every autonomous decision is logged. New decision points must write to `DECISION_LOG.md`.
5. The skill never blocks for a question that reasoning, research, or a test could answer.

## How to propose a change

1. Open an issue first for anything beyond a typo or doc fix. Describe the problem (not the patch).
2. If the issue gets a thumbs up, fork and branch.
3. Add or update tests under `scripts/` (shell scripts have a small bash harness; the run_tests / prod_check scripts have basic coverage in their own self-tests).
4. Run the prod gate locally before opening the PR:
   ```bash
   bash scripts/prod_check.sh .
   ```
5. Open the PR with a description that follows the README format: what changed, why, how to verify.

## Style

- Shell: `set -euo pipefail`, lowercase function names, prefer `bash` over `sh`.
- Python: 3.10+, stdlib only unless there is a strong reason. No new deps without an issue first.
- Markdown: short paragraphs. Sentence case. No em dashes. No AI vocab (delve, crucial, robust, leverage, foster, landscape).

## What I will not accept

- New external dependencies (the skill must work offline-ish; research tools are optional).
- Background jobs that bypass the eight-phase arc.
- Anything that auto-pushes a branch.
- "Cleanup" PRs that touch ten files for cosmetic reasons.

## Disclosure

Security issues: open a private security advisory on GitHub. Do not file a public issue.

## License

By contributing you agree your contribution is licensed under the MIT license (see LICENSE).
