# Autopilot — Notification Protocol

The user is away. When you talk to them, it has to land.

## Channels (in priority order)

1. **Telegram** via `jarvis_telegram_send` — primary. Reaches phone wherever they are.
2. **Glasses HUD** via `jarvis_glasses_display` — if they are wearing the G2.
3. **Voice** via `jarvis_say` — only if `jarvis_active_state` indicates home + AirPods.
4. **macOS notification** via `osascript -e 'display notification ...'` — local fallback.

`scripts/notify.sh` fans out to all channels automatically.

## When to send

There are exactly 3 reasons to ping during a run:

1. **`done`** — work complete, ready for review.
2. **`blocked`** — hard stop fired (see decision-rules.md).
3. **(rare) `progress`** — only for runs >2h, and only at major phase boundaries. NEVER more than every 60 min.

Default: stay silent until phase 8.

## `done` message format

Body (Telegram):

```
✅ Autopilot done — <feature-slug>

<one-line of what shipped>

Commits: <N> on branch <branch-name>
Tests: <N passed>, coverage <X%>
Run dir: <path>
Review: cat <REVIEW_SUMMARY.md path>

NOT pushed. You review then push.
```

Glasses HUD (max 80 chars):
```
✅ <feature-slug> ready. <N> commits. Review: <path-tail>
```

Voice (one sentence):
> "Autopilot complete, sir. <feature-slug> ready for review on the current branch."

macOS notification:
- title: `Autopilot ✅ <feature-slug>`
- subtitle: `<N> commits, <test-count> tests`
- body: `Review at <REVIEW_SUMMARY.md path>`
- sound: `Glass`

## `blocked` message format

Body (Telegram):

```
⛔ Autopilot blocked — <feature-slug>

Reason: <one-line>

Smallest decision needed: <one-line>

Context: <BLOCKED.md path>
Run dir: <path>

I will wait. Reply when you are ready.
```

Glasses HUD:
```
⛔ Autopilot blocked. <one-line reason>
```

Voice:
> "Sir, autopilot is blocked on <one-line>. I am holding."

macOS notification:
- title: `Autopilot ⛔ BLOCKED`
- subtitle: `<one-line reason>`
- body: `<BLOCKED.md path>`
- sound: `Sosumi`

## `progress` message format (use sparingly)

Body (Telegram):

```
🛠 Autopilot progress — <feature-slug>

Phase: <phase-name> (<N>/8)
Elapsed: <Xh Ym>
ETA: ~<Z> min

Run log: <path>
```

Only fire if:
- Total elapsed > 2h
- AND last `progress` ping was > 60min ago
- AND we crossed a major phase boundary (3→4, 4→5, 5→6, 6→7).

NEVER spam. Voice channel is muted for `progress` pings.

## Implementation contract — scripts/notify.sh

The script accepts:

```bash
notify.sh done
notify.sh blocked "<one-line reason>"
notify.sh progress "<short status>"
```

It reads `$AUTOPILOT_RUN_DIR/RUN_LOG.md` and `$AUTOPILOT_RUN_DIR/REVIEW_SUMMARY.md` to assemble message bodies. It calls each channel via:

- Telegram: `jarvis_telegram_send` MCP tool (autopilot script wraps this; if MCP unavailable from inside bash, it writes to a queue file and exits with a code that signals Claude to invoke the tool directly).
- Glasses: same wrap pattern via `jarvis_glasses_display`.
- Voice: same via `jarvis_say` (conditional on home + airpods).
- macOS: `osascript -e 'display notification "..." with title "..." sound name "..."'` direct.

Because some Jarvis MCP calls are not directly invocable from a bash subshell, the script emits structured "pending notifications" to `$AUTOPILOT_RUN_DIR/.notify-queue.json`. After running the script, the autopilot Claude calls the MCP tools listed in that file, in order, then deletes the queue file.

This indirection keeps the script idempotent and testable, and survives transient MCP failures.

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

## Memory write after notify

After successful `done` notify:

1. `jarvis_save_memory` with: `Autopilot shipped <feature-slug>. <one-paragraph summary>. Run dir: <path>. Branch: <branch>. Commits: <N>.`
2. `jarvis_promote_to_fact` for the key artifact (e.g. `feature.<slug>.commit_sha` → `<sha>`).
3. Append a one-line entry to `~/.autopilot/index.md` (or create it): `2026-05-24 <feature-slug> <branch> <run-dir-path>`. Keeps a chronological index of all autopilot runs.

## Memory write after blocked

After `blocked` notify:

1. `jarvis_save_memory` with: `Autopilot blocked on <feature-slug>. Reason: <one-line>. Awaiting user decision. Run dir: <path>.`
2. Do NOT promote to fact (no completed artifact yet).
