#!/usr/bin/env bash
# Auto-detect the project's test runner and run all tests with coverage.
# Returns nonzero on any failure.
#
# Detection order (first match wins):
#   1. vitest.config.{ts,js,mjs}        -> bunx vitest run --coverage
#   2. package.json with "test" script  -> bun run test
#   3. bun.lockb + no vitest config     -> bun test --coverage
#   4. jest.config.{ts,js,cjs}          -> bunx jest --coverage
#   5. pyproject.toml with pytest       -> uv run pytest --cov
#   6. requirements.txt + tests/        -> python -m pytest
#   7. Cargo.toml                        -> cargo test --all-features
#   8. go.mod                            -> go test -race -cover ./...
#
# Anything else: exits with a clear "no test runner detected" message.

set -euo pipefail

ROOT="${1:-$(pwd)}"
cd "$ROOT"

log() { printf '[autopilot:test] %s\n' "$*"; }

run() {
  log "running: $*"
  "$@"
}

# 1. vitest
has_vitest=0
for f in vitest.config.ts vitest.config.js vitest.config.mjs vitest.config.cjs; do
  [ -f "$f" ] && has_vitest=1 && break
done
if [ "$has_vitest" -eq 1 ]; then
  if command -v bunx >/dev/null 2>&1; then
    run bunx vitest run --coverage
  else
    run npx vitest run --coverage
  fi
  exit 0
fi

# 2. package.json with test script
if [ -f package.json ] && grep -q '"test"\s*:' package.json; then
  if command -v bun >/dev/null 2>&1; then
    run bun run test
  else
    run npm test
  fi
  exit 0
fi

# 3. bun without a config
if [ -f bun.lockb ] || [ -f bunfig.toml ]; then
  if command -v bun >/dev/null 2>&1; then
    run bun test --coverage
    exit 0
  fi
fi

# 4. jest
has_jest=0
for f in jest.config.ts jest.config.js jest.config.cjs jest.config.mjs; do
  [ -f "$f" ] && has_jest=1 && break
done
if [ "$has_jest" -eq 1 ]; then
  if command -v bunx >/dev/null 2>&1; then
    run bunx jest --coverage
  else
    run npx jest --coverage
  fi
  exit 0
fi

# 5. python with pyproject + pytest dep
if [ -f pyproject.toml ] && grep -qE 'pytest' pyproject.toml; then
  if command -v uv >/dev/null 2>&1; then
    run uv run pytest --cov --cov-report=term-missing
  else
    run python -m pytest --cov --cov-report=term-missing
  fi
  exit 0
fi

# 6. requirements.txt + tests/ dir
if [ -f requirements.txt ] && [ -d tests ]; then
  run python -m pytest -v
  exit 0
fi

# 7. Rust
if [ -f Cargo.toml ]; then
  run cargo test --all-features
  exit 0
fi

# 8. Go
if [ -f go.mod ]; then
  run go test -race -cover ./...
  exit 0
fi

log "no test runner detected. Set one up before commit."
exit 2
