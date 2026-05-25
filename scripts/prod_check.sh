#!/usr/bin/env bash
# Autopilot prod-readiness gate. Runs the full prod checklist.
# Returns 0 only if every required check passes.
#
# Usage: prod_check.sh [project-root]
#
# What it does (best-effort, per detected project shape):
#   - typecheck
#   - lint
#   - build
#   - run_tests.sh
#   - dependency audit
#   - secret scan (gitleaks if available, fallback to grep)
#   - bundle-size budget check (web only, soft)
#
# Each check writes a short pass/fail line. The script keeps going past
# soft failures, then aggregates and exits nonzero if any HARD check failed.

set -uo pipefail

ROOT="${1:-$(pwd)}"
cd "$ROOT"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

FAILS=0
SOFT_FAILS=0
REPORT=()

step() {
  local label="$1"; shift
  printf '\n=== %s ===\n' "$label"
  if "$@"; then
    REPORT+=("PASS  $label")
  else
    REPORT+=("FAIL  $label")
    FAILS=$((FAILS+1))
  fi
}

soft() {
  local label="$1"; shift
  printf '\n--- %s (soft) ---\n' "$label"
  if "$@"; then
    REPORT+=("PASS  $label (soft)")
  else
    REPORT+=("SOFT-FAIL  $label")
    SOFT_FAILS=$((SOFT_FAILS+1))
  fi
}

# ---- typecheck ----
typecheck() {
  if [ -f tsconfig.json ]; then
    if command -v bunx >/dev/null 2>&1; then
      bunx tsc --noEmit
    else
      npx tsc --noEmit
    fi
    return $?
  fi
  if [ -f pyproject.toml ] && grep -qE 'mypy' pyproject.toml; then
    if command -v uv >/dev/null 2>&1; then
      uv run mypy . && return 0 || return $?
    else
      python -m mypy . ; return $?
    fi
  fi
  echo "(no typecheck configured — skipping)"
  return 0
}

# ---- lint ----
lint() {
  if [ -f .eslintrc.json ] || [ -f eslint.config.js ] || [ -f eslint.config.mjs ] || \
     ( [ -f package.json ] && grep -q '"eslint"' package.json ); then
    if command -v bunx >/dev/null 2>&1; then
      bunx eslint . --max-warnings=0
    else
      npx eslint . --max-warnings=0
    fi
    return $?
  fi
  if [ -f pyproject.toml ] && grep -qE 'ruff' pyproject.toml; then
    if command -v uv >/dev/null 2>&1; then
      uv run ruff check . && return 0 || return $?
    fi
    ruff check . ; return $?
  fi
  echo "(no linter configured — skipping)"
  return 0
}

# ---- build ----
build() {
  if [ -f package.json ] && grep -q '"build"\s*:' package.json; then
    if command -v bun >/dev/null 2>&1; then
      bun run build
    else
      npm run build
    fi
    return $?
  fi
  if [ -f Cargo.toml ]; then
    cargo build --release ; return $?
  fi
  if [ -f go.mod ]; then
    go build ./... ; return $?
  fi
  echo "(no build step configured — skipping)"
  return 0
}

# ---- tests ----
tests() {
  bash "$SCRIPT_DIR/run_tests.sh" "$ROOT"
}

# ---- dependency audit ----
audit() {
  local rc=0
  if [ -f package.json ]; then
    if command -v bun >/dev/null 2>&1 && bun audit --help >/dev/null 2>&1; then
      bun audit || rc=$?
    elif command -v npm >/dev/null 2>&1; then
      npm audit --omit=dev --audit-level=high || rc=$?
    fi
  fi
  if [ -f pyproject.toml ]; then
    if command -v uv >/dev/null 2>&1; then
      uv run pip-audit || rc=$?
    elif command -v pip-audit >/dev/null 2>&1; then
      pip-audit || rc=$?
    fi
  fi
  if [ -f Cargo.toml ] && command -v cargo-audit >/dev/null 2>&1; then
    cargo audit || rc=$?
  fi
  return $rc
}

# ---- secret scan ----
secret_scan() {
  if command -v gitleaks >/dev/null 2>&1; then
    gitleaks detect --no-banner --redact -v
    return $?
  fi
  # Fallback: best-effort grep for common secret prefixes in the diff.
  if [ -f "${AUTOPILOT_RUN_DIR:-/nonexistent}/.start_sha" ]; then
    local sha
    sha=$(cat "$AUTOPILOT_RUN_DIR/.start_sha")
    if [ "$sha" != "none" ] && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      # Match common API-key prefixes and obvious credential words.
      if git diff "${sha}..HEAD" | grep -EiC0 '^\+.*((sk-[A-Za-z0-9]{20,})|(pk_(live|test)_)|(AKIA[0-9A-Z]{16})|(BEGIN[ _]+(RSA|EC|OPENSSH|DSA)[ _]+PRIVATE KEY))' >&2; then
        echo "Possible secret prefix in diff (manual review needed)." >&2
        return 1
      fi
    fi
  fi
  echo "(gitleaks not installed; soft-passed with prefix grep)"
  return 0
}

# ---- bundle size budget (soft) ----
bundle_check() {
  if [ -d .next ] || [ -d dist ] || [ -d build ]; then
    # Just report largest files. The threshold is human-judged.
    find .next dist build -type f \( -name '*.js' -o -name '*.css' -o -name '*.wasm' \) 2>/dev/null \
      | xargs -I{} du -k {} 2>/dev/null | sort -nr | head -10 || true
  else
    echo "(no build output directory — skipping)"
  fi
  return 0
}

step "typecheck" typecheck
step "lint" lint
step "build" build
step "tests" tests
step "dependency audit" audit
step "secret scan" secret_scan
soft "bundle size" bundle_check

printf '\n=== prod_check summary ===\n'
for line in "${REPORT[@]}"; do
  printf '  %s\n' "$line"
done

if [ "$FAILS" -gt 0 ]; then
  printf '\n%d hard failure(s). Fix before commit.\n' "$FAILS" >&2
  exit 1
fi
if [ "$SOFT_FAILS" -gt 0 ]; then
  printf '\n%d soft failure(s). Review but not blocking.\n' "$SOFT_FAILS" >&2
fi
printf '\nprod_check: PASS\n'
exit 0
