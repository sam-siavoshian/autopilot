---
name: Bug report
about: Something autopilot did wrong on a real run
title: ""
labels: bug
---

## What you asked autopilot to do

The exact prompt you gave (or as close as you remember).

## What happened

What you saw at the end of the run. Attach the relevant pieces from `~/.autopilot/runs/<slug>-<ts>/`:

- `RUN_LOG.md`
- `DECISION_LOG.md`
- `BLOCKED.md` (if it stopped)
- `REVIEW_SUMMARY.md` (if it finished)

## What you expected

What a correct run would have produced.

## Environment

- macOS version:
- Claude Code version:
- Shell:
- Stack of the project autopilot was working in (Node / Bun / Python / Rust / Go / other):

## Anything else

Logs, screenshots, anything that helps reproduce.
