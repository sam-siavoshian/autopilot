#!/usr/bin/env bash
# Autopilot run initializer.
# Usage: init_run.sh "<short-slug>"
# Prints the absolute path of the new run dir on stdout.

set -euo pipefail

SLUG="${1:-unnamed}"
# Sanitize slug to a safe filename: lowercase, alnum + dash, max 40 chars.
SAFE_SLUG=$(printf '%s' "$SLUG" \
  | tr '[:upper:]' '[:lower:]' \
  | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g' \
  | cut -c1-40)
[ -z "$SAFE_SLUG" ] && SAFE_SLUG="unnamed"

TS=$(date -u +%Y%m%dT%H%M%SZ)
ROOT="${AUTOPILOT_HOME:-$HOME/.autopilot}"
RUN_DIR="$ROOT/runs/${SAFE_SLUG}-${TS}"

mkdir -p "$RUN_DIR" "$RUN_DIR/research" "$RUN_DIR/design" "$RUN_DIR/screenshots"

# Snapshot starting state.
{
  echo "# Autopilot run state snapshot"
  echo "Created: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Slug: $SAFE_SLUG"
  echo "CWD: $(pwd)"
  echo
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "## Git"
    echo "Branch: $(git branch --show-current 2>/dev/null || echo detached)"
    echo "HEAD: $(git rev-parse HEAD 2>/dev/null || echo none)"
    echo "Status:"
    git status --short
    echo
    echo "Remote:"
    git remote -v
  else
    echo "## Git: not a git repo"
  fi
  echo
  echo "## Top-level files"
  ls -la | head -30
} > "$RUN_DIR/state_before.txt" 2>&1 || true

# Persist the start SHA for diff bracketing.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git rev-parse HEAD > "$RUN_DIR/.start_sha" 2>/dev/null || echo "none" > "$RUN_DIR/.start_sha"
else
  echo "none" > "$RUN_DIR/.start_sha"
fi

# Resolve the skill dir from this script's location.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Copy templates into the run dir.
cp "$SKILL_DIR/assets/RUN_LOG.md.template" "$RUN_DIR/RUN_LOG.md"
cp "$SKILL_DIR/assets/DECISION_LOG.md.template" "$RUN_DIR/DECISION_LOG.md"
cp "$SKILL_DIR/assets/REVIEW_SUMMARY.md.template" "$RUN_DIR/REVIEW_SUMMARY.md"

# Interpolate slug + timestamp into RUN_LOG header.
# Cross-platform sed: write to temp, move back.
sed -e "s|{{SLUG}}|$SAFE_SLUG|g" \
    -e "s|{{TIMESTAMP}}|$TS|g" \
    -e "s|{{RUN_DIR}}|$RUN_DIR|g" \
    "$RUN_DIR/RUN_LOG.md" > "$RUN_DIR/RUN_LOG.md.tmp"
mv "$RUN_DIR/RUN_LOG.md.tmp" "$RUN_DIR/RUN_LOG.md"

sed -e "s|{{SLUG}}|$SAFE_SLUG|g" \
    -e "s|{{TIMESTAMP}}|$TS|g" \
    "$RUN_DIR/DECISION_LOG.md" > "$RUN_DIR/DECISION_LOG.md.tmp"
mv "$RUN_DIR/DECISION_LOG.md.tmp" "$RUN_DIR/DECISION_LOG.md"

sed -e "s|{{SLUG}}|$SAFE_SLUG|g" \
    -e "s|{{TIMESTAMP}}|$TS|g" \
    "$RUN_DIR/REVIEW_SUMMARY.md" > "$RUN_DIR/REVIEW_SUMMARY.md.tmp"
mv "$RUN_DIR/REVIEW_SUMMARY.md.tmp" "$RUN_DIR/REVIEW_SUMMARY.md"

# Index entry for the chronological log of all autopilot runs.
INDEX="$ROOT/index.md"
[ -f "$INDEX" ] || printf '# Autopilot runs\n\n' > "$INDEX"
printf '%s — %s — %s\n' "$TS" "$SAFE_SLUG" "$RUN_DIR" >> "$INDEX"

# Print the run dir last so callers can capture it cleanly.
echo "$RUN_DIR"
