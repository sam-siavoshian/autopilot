#!/usr/bin/env bash
# Multi-channel notify for autopilot.
# Usage:
#   notify.sh done
#   notify.sh blocked "<one-line reason>"
#   notify.sh progress "<short status>"
#
# The script writes structured notification entries to
# $AUTOPILOT_RUN_DIR/.notify-queue.json. The autopilot Claude reads
# the queue and invokes the actual MCP tools (telegram, glasses, voice).
# It also fires the macOS notification directly via osascript.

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
    TELEGRAM_BODY="✅ Autopilot done — $SLUG

$COMMIT_COUNT commits on branch $BRANCH.

Review: $SUMMARY_PATH
Run dir: $AUTOPILOT_RUN_DIR

NOT pushed. You review then push."
    GLASSES_BODY="✅ $SLUG ready — $COMMIT_COUNT commits"
    VOICE_BODY="Autopilot complete, sir. $SLUG is ready for review on the current branch."
    MAC_TITLE="Autopilot ✅ $SLUG"
    MAC_SUBTITLE="$COMMIT_COUNT commits ready for review"
    MAC_BODY="Review at $SUMMARY_PATH"
    MAC_SOUND="Glass"
    ;;
  blocked)
    REASON="${EXTRA:-no reason supplied}"
    TELEGRAM_BODY="⛔ Autopilot blocked — $SLUG

Reason: $REASON

Context: $BLOCKED_PATH
Run dir: $AUTOPILOT_RUN_DIR

I will wait. Reply when ready."
    GLASSES_BODY="⛔ Blocked: $REASON"
    VOICE_BODY="Sir, autopilot is blocked on $REASON. I am holding."
    MAC_TITLE="Autopilot ⛔ BLOCKED"
    MAC_SUBTITLE="$REASON"
    MAC_BODY="$BLOCKED_PATH"
    MAC_SOUND="Sosumi"
    ;;
  progress)
    STATUS="${EXTRA:-progress}"
    TELEGRAM_BODY="🛠 Autopilot progress — $SLUG

$STATUS

Run log: $AUTOPILOT_RUN_DIR/RUN_LOG.md"
    GLASSES_BODY="🛠 $SLUG — $STATUS"
    VOICE_BODY=""   # silent on progress
    MAC_TITLE="Autopilot 🛠 $SLUG"
    MAC_SUBTITLE="$STATUS"
    MAC_BODY="$AUTOPILOT_RUN_DIR/RUN_LOG.md"
    MAC_SOUND="Tink"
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

T_TELEGRAM=$(printf '%s' "$TELEGRAM_BODY" | json_escape)
T_GLASSES=$(printf '%s' "$GLASSES_BODY" | json_escape)
T_VOICE=$(printf '%s' "$VOICE_BODY" | json_escape)
T_MODE=$(printf '%s' "$MODE" | json_escape)
T_TS=$(printf '%s' "$TS" | json_escape)

# Build the queue file. One JSON object with the channels Claude must fire.
cat > "$QUEUE" <<EOF
{
  "mode": $T_MODE,
  "timestamp": $T_TS,
  "channels": {
    "telegram": $T_TELEGRAM,
    "glasses": $T_GLASSES,
    "voice": $T_VOICE
  }
}
EOF

# Fire macOS notification directly. Best-effort.
if command -v osascript >/dev/null 2>&1; then
  # AppleScript needs literal double-quoted strings; escape any double-quotes in inputs.
  esc() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
  osascript <<APPLESCRIPT >/dev/null 2>&1 || true
display notification "$(esc "$MAC_BODY")" with title "$(esc "$MAC_TITLE")" subtitle "$(esc "$MAC_SUBTITLE")" sound name "$MAC_SOUND"
APPLESCRIPT
fi

echo "$QUEUE"
