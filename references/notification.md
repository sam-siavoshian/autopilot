# Autopilot — Notification Protocol

The user is away. When you talk to them, it has to land.

## Channels

The skill is channel-agnostic. `scripts/notify.sh` writes a structured `.notify-queue.json` describing the message body for each channel. The autopilot Claude then invokes whatever MCP tools the user has configured.

Four channel slots:

1. **`push`** (primary). Reaches the phone. Substitute any push MCP tool: Telegram bot, Pushover, ntfy, Discord webhook, Apple push, custom.
2. **`hud`** (optional). Short on-screen overlay if the user has a wearable / glass HUD MCP tool.
3. **`tts`** (optional). Spoken notification via a TTS MCP tool. Only fire if the user marked active state as home + audio output ready.
4. **`desktop`** (always on). macOS `osascript` banner, or Linux `notify-send`. Fired directly by the script.

If a slot has no configured MCP tool, the autopilot Claude silently drops that channel.

## When to send

Three reasons to ping during a run:

1. **`done`** — work complete, ready for review.
2. **`blocked`** — hard stop fired (see decision-rules.md).
3. **(rare) `progress`** — only for runs >2h, only at major phase boundaries. NEVER more than every 60 min.

Default: silent until phase 8.

## `done` message format

`push` body:
```
✅ Autopilot done — <feature-slug>

<one-line of what shipped>

Commits: <N> on branch <branch-name>
Tests: <N passed>, coverage <X%>
Run dir: <path>
Review: cat <REVIEW_SUMMARY.md path>

NOT pushed. You review then push.
```

`hud` body (max 80 chars):
```
✅ <feature-slug> ready. <N> commits. Review: <path-tail>
```

`tts` body (one sentence):
> "Autopilot complete. <feature-slug> ready for review on the current branch."

`desktop` notification:
- title: `Autopilot ✅ <feature-slug>`
- subtitle: `<N> commits, <test-count> tests`
- body: `Review at <REVIEW_SUMMARY.md path>`
- sound: `Glass` (macOS) / default (Linux)

## `blocked` message format

`push` body:
```
⛔ Autopilot blocked — <feature-slug>

Reason: <one-line>

Smallest decision needed: <one-line>

Context: <BLOCKED.md path>
Run dir: <path>

I will wait. Reply when you are ready.
```

`hud` body:
```
⛔ Autopilot blocked. <one-line reason>
```

`tts` body:
> "Autopilot is blocked on <one-line>. Holding."

`desktop` notification:
- title: `Autopilot ⛔ BLOCKED`
- subtitle: `<one-line reason>`
- body: `<BLOCKED.md path>`
- sound: `Sosumi` (macOS) / default (Linux)

## `progress` message format (use sparingly)

`push` body:
```
🛠 Autopilot progress — <feature-slug>

Phase: <phase-name> (<N>/8)
Elapsed: <Xh Ym>
ETA: ~<Z> min

Run log: <path>
```

Only fire if:
- Total elapsed > 2h
- AND last `progress` ping was > 60 min ago
- AND we crossed a major phase boundary (3→4, 4→5, 5→6, 6→7).

NEVER spam. `tts` channel is muted for `progress` pings.

## Implementation contract — scripts/notify.sh

The script accepts:
```bash
notify.sh done
notify.sh blocked "<one-line reason>"
notify.sh progress "<short status>"
```

It reads `$AUTOPILOT_RUN_DIR/RUN_LOG.md` and `$AUTOPILOT_RUN_DIR/REVIEW_SUMMARY.md` to assemble message bodies. It then:

- Writes structured per-channel bodies to `$AUTOPILOT_RUN_DIR/.notify-queue.json`. The autopilot Claude reads this queue and invokes whichever push/hud/tts MCP tools are configured.
- Fires the `desktop` channel directly via `osascript` (macOS) or `notify-send` (Linux).

This indirection keeps the script idempotent and testable, and works regardless of which push stack the user has plugged in.

## What goes in the message

- One-line summary of what shipped (matches REVIEW_SUMMARY.md heading)
- Branch + commit count + test count + coverage
- Path to REVIEW_SUMMARY.md
- "NOT pushed" reminder
- Any open items count

Do NOT include:
- The full diff
- Internal stack traces
- Implementation details

Keep it scannable on a phone lock screen.

## After-notify housekeeping (optional)

If the user has a persistent-memory MCP tool, write a one-paragraph summary of what shipped + run dir path after a `done` notify. If they have a fact/key-value memory tool, also promote the key shipped artifact (e.g. `feature.<slug>.commit_sha` → `<sha>`).

Append a one-line entry to `~/.autopilot/index.md` (or create it):
```
<UTC date> <feature-slug> <branch> <run-dir-path>
```
This keeps a chronological index of all autopilot runs, regardless of which memory MCP tool is or is not configured.

After a `blocked` notify, if memory MCP is configured: write `Autopilot blocked on <feature-slug>. Reason: <one-line>. Awaiting user decision. Run dir: <path>.` Do NOT promote to a fact (no completed artifact yet).
