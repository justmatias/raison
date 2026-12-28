# raison

Every test needs a reason to exist. The name comes from "raison d'être".

> No tool code yet. See [docs/spec.md](docs/spec.md) for the design overview, [ARCHITECTURE.md](ARCHITECTURE.md) for the [`.ael/`](.ael) architecture spec, and GitHub issues `#27`–`#38` for the MVP build plan.

## Why

Coding agents add tests far more often than they remove them, duplicate tests across folders, and test small edge cases through slow CLI subprocesses. raison keeps the suite lean, fast, and legible in deterministic CI — with **no LLM** and **no source rewriting**.

## How it works

1. **Behavior registry (`behaviors.toml`):** every test function binds 1-to-1 to a plain-English behavior, its target source module(s), and its execution layer (`unit`, `tool`, or `cli`), sorted by target module so related behaviors sit adjacent in PR diffs.
2. **Single-pass trace verification:** attach the tracer plugin to your existing test run (`pytest --raison-trace=.raison/trace.json`) so tests run only once; `raison check --trace .raison/trace.json` then verifies bindings, orphans, skips/deselections, in-function target liveness, exact layer honesty, and canonical ordering in milliseconds.
3. **Repo-wide ceilings (`raison.toml`):** caps `cli` behaviors, unverified behaviors, total behaviors, total cases, and optional test-to-source ratio from `merge-base` in CI so the suite cannot drift silently.

```toml
[behaviors."booking.pricing.rejects_zero_nights"]
summary = "booking fails when the stay has zero nights"
test = "tests/test_booking.py::test_rejects_zero_nights"
targets = ["src/booking/pricing.py"]
layer = "unit"
```

## Commands

| Command | Purpose |
|---|---|
| `pytest --raison-trace=<file>` | Run your test suite once and emit a versioned trace JSON file |
| `raison init --trace <file>` | Scaffold `raison.toml` and `behaviors.toml` from a trace file |
| `raison fmt` | Sort `behaviors.toml` into canonical target-grouped order |
| `raison trace --trace <file>` | Print traced targets, execution layer, and runtime per test |
| `raison check --trace <file>` | Verify registry, liveness, layers, ordering, and ceilings (`0` pass, `1` violations, `2` unjudgeable) |

`raison check` never modifies or deletes tests automatically — it reports each violation and what clears it so the author (agent or human) decides what to consolidate or remove.

## Contributing

See [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md) for setup (`mise`), checks, and pull request rules.
