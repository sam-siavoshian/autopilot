#!/usr/bin/env python3
"""Append a structured decision entry to the autopilot DECISION_LOG.md.

Usage:
    decision_log.py "<title>" "<choice>" "<why>" "<alternatives>" [--reversibility two-way|one-way]

Environment:
    AUTOPILOT_RUN_DIR must be set and exist.
"""
from __future__ import annotations

import argparse
import datetime as dt
import os
import sys
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser(description="Append a decision entry to DECISION_LOG.md")
    parser.add_argument("title", help="Short decision title")
    parser.add_argument("choice", help="The choice that was made")
    parser.add_argument("why", help="Why this choice was made")
    parser.add_argument("alternatives", help="Alternatives considered (comma-separated or sentence)")
    parser.add_argument(
        "--reversibility",
        choices=["two-way", "one-way"],
        default="two-way",
        help="Reversibility classification (default: two-way)",
    )
    parser.add_argument(
        "--run-dir",
        default=os.environ.get("AUTOPILOT_RUN_DIR", ""),
        help="Override AUTOPILOT_RUN_DIR (for tests).",
    )
    args = parser.parse_args()

    run_dir = args.run_dir.strip()
    if not run_dir:
        print("AUTOPILOT_RUN_DIR not set", file=sys.stderr)
        return 2

    run_path = Path(run_dir)
    if not run_path.is_dir():
        print(f"AUTOPILOT_RUN_DIR={run_dir} does not exist or is not a dir", file=sys.stderr)
        return 2

    log_file = run_path / "DECISION_LOG.md"
    if not log_file.exists():
        # Create a minimal header if missing.
        log_file.write_text("# Autopilot decision log\n\n")

    ts = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")

    def sanitize(s: str) -> str:
        # Strip control chars except newline/tab; collapse triple+ newlines.
        cleaned = "".join(c for c in s if c == "\n" or c == "\t" or ord(c) >= 32)
        while "\n\n\n" in cleaned:
            cleaned = cleaned.replace("\n\n\n", "\n\n")
        return cleaned.strip()

    entry = (
        f"\n## {ts} — {sanitize(args.title)}\n"
        f"**Choice**: {sanitize(args.choice)}\n"
        f"**Why**: {sanitize(args.why)}\n"
        f"**Alternatives considered**: {sanitize(args.alternatives)}\n"
        f"**Reversibility**: {args.reversibility}\n"
    )

    with log_file.open("a", encoding="utf-8") as f:
        f.write(entry)

    print(str(log_file))
    return 0


if __name__ == "__main__":
    sys.exit(main())
