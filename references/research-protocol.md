# Autopilot — Research Protocol

When and how to fan out research subagents. Aggressive but disciplined.

## The single decision

Before spawning ANY research subagent, answer:

> "Can I resolve this in <60s by reading 2-3 files in this repo, calling a single MCP tool, or by reasoning from things I already know in this session?"

- Yes → just do it. Don't waste a subagent.
- No → spawn the right tool/subagent below.

## Tool → question type map

| Question | Tool | Notes |
|----------|------|-------|
| Library/framework API surface, version-specific behavior | `mcp__plugin_context7_context7__resolve-library-id` → `mcp__plugin_context7_context7__query-docs` | Always BEFORE web search for known libs |
| GitHub code patterns, existing impls | `nia github` OR `nia tracer` | Tracer for multi-step traversal |
| Indexed repo deep read | `nia search` (mode: index/grep/read) | If repo already indexed via `nia repos` |
| npm/PyPI/crates package metadata | `nia packages` | Versions, alternatives, recent updates |
| Research papers | `nia papers` | arXiv-indexed |
| HF models/datasets | `nia datasets` | |
| Latest world state | `jarvis_research` | Slow but fresh, has unlimited credits |
| Prior decisions for this user | `jarvis_search_memories`, `jarvis_get_fact`, `jarvis_query_beliefs` | Always check before guessing |
| Indexed personal context (Notes, iMessage, Safari, etc) | `nia personal` then `nia search` | |
| Multi-step deep research | `nia oracle` | Background, can take minutes |
| Multi-step over indexed PDFs | `nia document` | |
| Single URL fetch | `jarvis_fetch_url` | |

## Spawn an Agent subagent when

- Question requires reading >5 files
- Question requires running >3 MCP queries
- Question has multiple independent sub-questions (parallel them)
- Result will be large and you want it summarized rather than dumped into your main context

## Parallel dispatch pattern (mandatory for 2+ independent questions)

Send a SINGLE message with multiple `Agent` tool calls. Example structure:

```
Agent#1 — research "How does Stripe Connect handle delayed payouts vs instant?"
  subagent_type: general-purpose
  prompt: <self-contained brief incl. context, exact question, what to return>

Agent#2 — research "Latest Supabase RLS patterns for multi-tenant SaaS"
  subagent_type: general-purpose
  prompt: <self-contained brief>

Agent#3 — research "React Server Components data fetching patterns 2026"
  subagent_type: general-purpose
  prompt: <self-contained brief>
```

All three return in parallel. Synthesize results in your main context.

## Subagent brief template

Each research Agent prompt MUST include:

1. **One-line goal** — what is being decided
2. **Context** — feature being built, current run dir, plan.md location
3. **Specific question** — narrow, answerable, with success criteria
4. **Preferred tools** — context7 first, then nia, then web. Don't recite from training.
5. **Output format** — "Return a markdown summary under 300 words with: TL;DR, 3 key findings with citations, recommended approach, anything that surprised you. Save to `$AUTOPILOT_RUN_DIR/research/<topic>.md` then return the path."
6. **Hard limits** — token / time budget. Under 5 minutes, under 5 tool calls if simple.

## What NOT to research

- Syntax questions ("how do I write a for loop in Go") — reason from knowledge
- Things settled earlier in the run (check DECISION_LOG.md first)
- Questions whose answer doesn't change implementation (don't ask if you won't act on it)
- "Best framework" debates when the repo already chose one — match the repo

## Anti-patterns

- ❌ Spawning a subagent to look up a docstring you can read with a single `Read`
- ❌ Running serial research when parallel is possible
- ❌ Asking the user a question that any of the tools above could have answered
- ❌ Falling back to generic web search when `context7` covers the lib
- ❌ Reading 50 files manually when `nia search` would answer in one call
- ❌ Re-doing research already in `$AUTOPILOT_RUN_DIR/research/` — check first

## When to use jarvis_orchestrate vs Agent

- `jarvis_orchestrate` — when you want Jarvis's persona+memory to drive a sub-task with your tools. Higher overhead.
- `Agent` (general-purpose / Explore) — when you want a clean subagent on a single research question. Default for research.

## Aggregating findings

After all research returns:
1. Read each `$AUTOPILOT_RUN_DIR/research/<topic>.md`
2. Synthesize the cross-cutting decisions into `$AUTOPILOT_RUN_DIR/research/SYNTHESIS.md`
3. Update plan.md with concrete decisions ("we will use X because Y, citing research/topic-2.md")
4. Log the picks in DECISION_LOG.md
