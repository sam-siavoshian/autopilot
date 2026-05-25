#!/usr/bin/env bash
# Multi-channel notify for autopilot.
# Usage:
#   notify.sh done
#   notify.sh blocked "<one-line reason>"
#   notify.sh progress "<short status>"
#
# Writes structured per-channel message bodies to
# $AUTOPILOT_RUN_DIR/.notify-queue.json. The autopilot Claude reads
# the queue and invokes whichever push/hud/tts MCP tools the user
# has configured. Fires the local desktop banner directly via
# osascript (macOS) or notify-send (Linux).

set -euo pipefail

MODE="${1:-}"
EXTRA="${2:-}"

if [ -z "$MODE" ]; then
  echo "usage: notify.sh <done|blocked|progress> [reason-or-status]" >&2
  exit 2
fi

if [ -z "${AUTOPILOT_RUN_DIR:-}" ]; then
  echo "AUTOPILOT_RUN_DIR not set. Run init_run.sh first." >&2
  exit 2
fi

if [ ! -d "$AUTOPILOT_RUN_DIR" ]; then
  echo "AUTOPILOT_RUN_DIR=$AUTOPILOT_RUN_DIR does not exist." >&2
  exit 2
fi

QUEUE="$AUTOPILOT_RUN_DIR/.notify-queue.json"
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)

SLUG=$(basename "$AUTOPILOT_RUN_DIR")
SUMMARY_PATH="$AUTOPILOT_RUN_DIR/REVIEW_SUMMARY.md"
BLOCKED_PATH="$AUTOPILOT_RUN_DIR/BLOCKED.md"

# Pull commit count if in a repo and we have a start sha.
COMMIT_COUNT="0"
BRANCH="unknown"
if [ -f "$AUTOPILOT_RUN_DIR/.start_sha" ] && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  START_SHA=$(cat "$AUTOPILOT_RUN_DIR/.start_sha")
  if [ "$START_SHA" != "none" ]; then
    COMMIT_COUNT=$(git rev-list --count "${START_SHA}..HEAD" 2>/dev/null || echo "0")
  fi
  BRANCH=$(git branch --show-current 2>/dev/null || echo "detached")
fi

# Compose channel-specific message bodies.
case "$MODE" in
  done)
    PUSH_BODY="✅ Autopilot done — $SLUG

$COMMIT_COUNT commits on branch $BRANCH.

Review: $SUMMARY_PATH
Run dir: $AUTOPILOT_RUN_DIR

NOT pushed. You review then push."
    HUD_BODY="✅ $SLUG ready — $COMMIT_COUNT commits"
    TTS_BODY="Autopilot complete. $SLUG is ready for review on the current branch."
    DESKTOP_TITLE="Autopilot ✅ $SLUG"
    DESKTOP_SUBTITLE="$COMMIT_COUNT commits ready for review"
    DESKTOP_BODY="Review at $SUMMARY_PATH"
    DESKTOP_SOUND="Glass"
    ;;
  blocked)
    REASON="${EXTRA:-no reason supplied}"
    PUSH_BODY="⛔ Autopilot blocked — $SLUG

Reason: $REASON

Context: $BLOCKED_PATH
Run dir: $AUTOPILOT_RUN_DIR

I will wait. Reply when ready."
    HUD_BODY="⛔ Blocked: $REASON"
    TTS_BODY="Autopilot is blocked on $REASON. Holding."
    DESKTOP_TITLE="Autopilot ⛔ BLOCKED"
    DESKTOP_SUBTITLE="$REASON"
    DESKTOP_BODY="$BLOCKED_PATH"
    DESKTOP_SOUND="Sosumi"
    ;;
  progress)
    STATUS="${EXTRA:-progress}"
    PUSH_BODY="🛠 Autopilot progress — $SLUG

$STATUS

Run log: $AUTOPILOT_RUN_DIR/RUN_LOG.md"
    HUD_BODY="🛠 $SLUG — $STATUS"
    TTS_BODY=""   # silent on progress
    DESKTOP_TITLE="Autopilot 🛠 $SLUG"
    DESKTOP_SUBTITLE="$STATUS"
    DESKTOP_BODY="$AUTOPILOT_RUN_DIR/RUN_LOG.md"
    DESKTOP_SOUND="Tink"
    ;;
  *)
    echo "unknown mode: $MODE" >&2
    exit 2
    ;;
esac

# JSON-encode a string (handles backslash, quote, newline, control chars).
json_escape() {
  python3 -c 'import json,sys;print(json.dumps(sys.stdin.read()))'
}

T_PUSH=$(printf '%s' "$PUSH_BODY" | json_escape)
T_HUD=$(printf '%s' "$HUD_BODY" | json_escape)
T_TTS=$(printf '%s' "$TTS_BODY" | json_escape)
T_MODE=$(printf '%s' "$MODE" | json_escape)
T_TS=$(printf '%s' "$TS" | json_escape)

# Build the queue file. One JSON object with the channels Claude must fire.
cat > "$QUEUE" <<EOF
{
  "mode": $T_MODE,
  "timestamp": $T_TS,
  "channels": {
    "push": $T_PUSH,
    "hud": $T_HUD,
    "tts": $T_TTS
  }
}
EOF

# Fire the local desktop banner directly. Best-effort.
if command -v osascript >/dev/null 2>&1; then
  # AppleScript needs literal double-quoted strings; escape any double-quotes in inputs.
  esc() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
  osascript <<APPLESCRIPT >/dev/null 2>&1 || true
display notification "$(esc "$DESKTOP_BODY")" with title "$(esc "$DESKTOP_TITLE")" subtitle "$(esc "$DESKTOP_SUBTITLE")" sound name "$DESKTOP_SOUND"
APPLESCRIPT
elif command -v notify-send >/dev/null 2>&1; then
  notify-send "$DESKTOP_TITLE" "$DESKTOP_BODY" >/dev/null 2>&1 || true
fi

echo "$QUEUE"
