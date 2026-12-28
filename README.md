# raison

Every test needs a reason to exist. The name comes from "raison d'être".

> No tool code yet. The [spec](docs/spec.md) says what gets built, in what order, and what each step has to prove first.

## Goal

Keep coding agents from growing a bloated, slow, or opaque test suite with a trace-verified behavior registry (`behaviors.toml`) and repo-wide ceilings (`raison.toml`).

1. **Registry:** every collected test declares one plain-English behavior, its source target(s), and its execution layer (`unit`, `tool`, `cli`).
2. **Trace verification:** one deterministic CI run checks bindings, liveness, layer honesty, canonical ordering, and `[ceilings]` with no LLM and no source rewriting.
3. **Human and agent workflow:** `raison check` blocks on violations (exit `1`) and reports what clears each failure; it never modifies or deletes tests automatically.
