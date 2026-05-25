#!/usr/bin/env bash
# Assemble REVIEW_SUMMARY.md from the run dir's artifacts.
# Usage: summary.sh
#
# Reads from $AUTOPILOT_RUN_DIR and overwrites REVIEW_SUMMARY.md.
# The autopilot Claude should edit by hand after to add narrative.

set -euo pipefail

if [ -z "${AUTOPILOT_RUN_DIR:-}" ]; then
  echo "AUTOPILOT_RUN_DIR not set" >&2
  exit 2
fi
if [ ! -d "$AUTOPILOT_RUN_DIR" ]; then
  echo "AUTOPILOT_RUN_DIR=$AUTOPILOT_RUN_DIR does not exist" >&2
  exit 2
fi

SLUG=$(basename "$AUTOPILOT_RUN_DIR")
OUT="$AUTOPILOT_RUN_DIR/REVIEW_SUMMARY.md"
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)

START_SHA="none"
[ -f "$AUTOPILOT_RUN_DIR/.start_sha" ] && START_SHA=$(cat "$AUTOPILOT_RUN_DIR/.start_sha")

BRANCH="unknown"
HEAD_SHA="unknown"
COMMITS=""
DIFFSTAT=""

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  BRANCH=$(git branch --show-current 2>/dev/null || echo detached)
  HEAD_SHA=$(git rev-parse HEAD 2>/dev/null || echo none)
  if [ "$START_SHA" != "none" ]; then
    COMMITS=$(git log "${START_SHA}..HEAD" --oneline 2>/dev/null || true)
    DIFFSTAT=$(git diff --stat "${START_SHA}..HEAD" 2>/dev/null || true)
  fi
fi

DECISIONS=""
if [ -f "$AUTOPILOT_RUN_DIR/DECISION_LOG.md" ]; then
  # Just count headings and embed last few.
  DECISIONS=$(grep -c '^## ' "$AUTOPILOT_RUN_DIR/DECISION_LOG.md" 2>/dev/null || echo 0)
fi

cat > "$OUT" <<EOF
# Review Summary — $SLUG

Generated: $TS

## TL;DR

<one-paragraph summary of what shipped — fill in by hand>

## Status

- Branch: $BRANCH
- Start SHA: $START_SHA
- HEAD SHA: $HEAD_SHA
- Decisions logged: $DECISIONS (see DECISION_LOG.md)
- Run dir: $AUTOPILOT_RUN_DIR

## Commits

\`\`\`
$COMMITS
\`\`\`

## Diff stat

\`\`\`
$DIFFSTAT
\`\`\`

## What to verify

- [ ] Read \`DECISION_LOG.md\` for autonomous decisions.
- [ ] Skim the commit list above; each commit should be coherent on its own.
- [ ] Open the dev server, exercise the new feature end-to-end.
- [ ] Look at \`screenshots/\` if this touched UI.
- [ ] Glance at \`plan.md\` to confirm scope matches what you asked for.

## Open items

<list anything intentionally deferred, with rationale>

## How to ship

\`\`\`
git log $START_SHA..HEAD --stat
# if you like it:
git push origin $BRANCH
\`\`\`

## How to revert

\`\`\`
git reset --hard $START_SHA   # local-only nuke (loses uncommitted work, careful)
# or, safer:
git revert $START_SHA..HEAD
\`\`\`
EOF

echo "$OUT"
