# raison

Every test needs a reason to exist. The name comes from "raison d'être".

> No tool code yet. See [docs/spec.md](docs/spec.md) for the design overview, [`.ael/`](.ael/README.md) for the architecture spec, and GitHub issues `#27`–`#38` for the MVP build plan. The first version targets Python 3.12+ and pytest; other languages can plug in later.

## Why

Coding agents add tests far more often than they remove them, duplicate tests across folders, and test small edge cases through slow CLI subprocesses. raison keeps the suite lean, fast, and legible in deterministic CI — with **no LLM** and **no source rewriting**.

## How it works

1. **Behavior registry (`.raison/behaviors.toml`):** every test function binds 1-to-1 to a plain-English behavior, its target source module(s), and its execution layer (`unit`, `tool`, or `cli`), sorted by target module so related behaviors sit adjacent in PR diffs.
2. **Single-pass trace verification:** attach the tracer plugin to your existing test run (`pytest --raison-trace=.raison/traces/trace.json`) so tests run only once; `raison check --trace .raison/traces/trace.json` then verifies bindings, orphans, skips/deselections, in-function target liveness, exact layer honesty, and canonical ordering in milliseconds.
3. **Repo-wide ceilings (`.raison/raison.toml`):** caps `cli` behaviors, unverified behaviors, total behaviors, total cases, and optional test-to-source ratio so the suite cannot drift silently. In CI they come from `merge-base`, so a pull request cannot exceed a ceiling and raise it at once.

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
| `raison init --trace <file>` | Scaffold `.raison/` with `raison.toml`, `behaviors.toml` and a `.gitignore` for traces; needs `--force` to overwrite existing files |
| `raison fmt` | Sort `behaviors.toml` into canonical target-grouped order |
| `raison trace --trace <file>` | Print traced targets, execution layer, and runtime per test |
| `raison check --trace <file>` | Verify registry, liveness, layers, ordering, and ceilings |

Exit codes: `0` pass, `1` check violations, `2` refused request or unjudgeable run, such as a failing suite or an invalid trace.

`raison check` never modifies or deletes tests automatically — it reports each violation and what clears it so the author (agent or human) decides what to consolidate or remove.

## What it cannot judge

raison cannot tell whether a summary is honest, two live tests are duplicates, or one test crams in unrelated assertions. Tight ceilings limit the damage, and owners should review changes to `.raison/`, `conftest.py` and `.github/workflows/` through `CODEOWNERS`.

## Contributing

See [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md) for setup (`mise`), checks, and pull request rules.
