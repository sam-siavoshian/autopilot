# Autopilot — Research Protocol

When and how to fan out research subagents. Aggressive but disciplined.

## The single decision

Before spawning ANY research subagent, answer:

> "Can I resolve this in <60s by reading 2-3 files in this repo, calling a single MCP tool, or by reasoning from things I already know in this session?"

- Yes → just do it. Don't waste a subagent.
- No → spawn the right tool/subagent below.

## Tool → question type map

| Question | Preferred tool | Fallback |
|----------|----------------|----------|
| Library/framework API surface, version-specific behavior | context7 MCP (`resolve-library-id` → `query-docs`) | Web search |
| GitHub code patterns, existing implementations | Nia (github / tracer modes) | Manual `gh search code` |
| Indexed repo deep read | Nia search (index / grep / read modes) | Local `rg` / `grep` |
| npm / PyPI / crates package metadata | Nia packages | Direct registry fetch |
| Research papers | Nia papers (arXiv-indexed) | Web search |
| HuggingFace models / datasets | Nia datasets | HF web |
| Latest world state (versions, pricing, SDK changes) | Web-search MCP / live-fetch MCP | Generic web search |
| Prior decisions for this user | Your memory MCP tool (if configured) | Read `~/.autopilot/index.md` |
| Indexed personal context | Personal-context MCP (if configured) | Skip |
| Multi-step deep research | Background research MCP (e.g. Nia oracle) | Sequential subagents |
| Single URL fetch | `WebFetch` tool or any fetch MCP | curl |

If a row's preferred tool is not available in this session, fall through to the fallback. Never invent tool names. If neither preferred nor fallback is available, spawn an Agent subagent with web access.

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
4. **Preferred tools** — context7 first, then code-index MCP (Nia or similar), then web search. Don't recite from training.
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
- ❌ Falling back to generic web search when context7 covers the lib
- ❌ Reading 50 files manually when an indexed code-search MCP would answer in one call
- ❌ Re-doing research already in `$AUTOPILOT_RUN_DIR/research/` — check first

## Aggregating findings

After all research returns:
1. Read each `$AUTOPILOT_RUN_DIR/research/<topic>.md`
2. Synthesize the cross-cutting decisions into `$AUTOPILOT_RUN_DIR/research/SYNTHESIS.md`
3. Update plan.md with concrete decisions ("we will use X because Y, citing research/topic-2.md")
4. Log the picks in DECISION_LOG.md
