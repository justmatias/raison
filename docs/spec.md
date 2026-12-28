# raison spec

**Status:** draft 9, 2026-12-27. High-level overview of the Option C design (trace-verified behavior
registry with layer enforcement and repo-wide ceilings). Detailed architectural invariants,
constraints, decisions, and crate boundaries live in [`.ael/`](../.ael) (see
[ARCHITECTURE.md](../ARCHITECTURE.md)); the incremental build plan lives in GitHub issues
`#27`–`#38`.

## Problem

Coding agents add tests far more often than they remove them. In `rulepack`:

- 128 of 198 test-changing commits only added tests; only 10 only removed them.
- Across 275 PRs, the test-to-source line ratio grew from **1.05×** to **2.08×** (peaking at
  **2.12×**; 13,162 test lines vs. 6,340 source lines).
- Agents often test minor edge cases through slow CLI subprocesses (~1,045 ms median) instead of
  fast unit tests (~6.7 ms median) and duplicate tests in other folders.
- When code changes, nobody can easily tell what each test protects or which tests became stale.

## Idea

raison keeps a compact, repo-tracked map of **what every test protects** (`behaviors.toml`) and
enforces it in one deterministic CI pass — with **no LLM** and **no source rewriting** — paired
with **repo-wide ceilings** in `raison.toml`.

1. **Declare every protection once (`behaviors.toml`).** Each test function binds 1-to-1 to a
   plain-English behavior, its target source module(s), and its execution layer — `unit` (0
   subprocesses in `call`), `tool` (external subprocesses like `git`/`ast-grep` in `call`; fixture
   tool setup exempt), or `cli` (launches project CLI in `call` or a depended-on fixture) — sorted
   by target module so related behaviors sit adjacent in PR diffs.
2. **Verify every link from one trace (`pytest --raison-trace` + `raison check`).** You run your
   existing test command once with the language tracer plugin attached
   (`pytest --raison-trace=.raison/trace.json`), using `sys.monitoring` + a child-process shim to
   emit a versioned trace file. `raison check --trace .raison/trace.json` then verifies bindings,
   skips/deselections, in-function target liveness, exact execution layers, and canonical ordering
   without spawning a test runner.
3. **Cap drift and slow-test cost (`[ceilings]`).** Repo-wide ceilings on `cli` behaviors,
   unverified behaviors, total behaviors, total cases, and optional test-to-source ratio live in
   `raison.toml` (enforced from `merge-base` in CI). Once at a ceiling, an agent must consolidate,
   remove a stale test, or move a slow CLI test down to `unit`/`tool`.

## Commands

| Command | Purpose | Runs |
|---|---|---|
| `pytest --raison-trace=<file>` | Run your test suite once with the Python tracer plugin to emit a versioned trace JSON | Existing CI test step & locally |
| `raison init --trace <file>` | Scaffold `raison.toml` and `behaviors.toml` from a trace file (strict ratchet ceilings); needs `--force` to overwrite them | Once on onboarding |
| `raison fmt` | Sort `behaviors.toml` into canonical target-grouped order | Locally |
| `raison trace --trace <file>` | Print each test's traced targets, layer, and runtime from a trace file | Locally / debugging |
| `raison check --trace <file>` | Verify registry, liveness, layers, ordering, and ceilings (strictly binary pass/fail) | CI (`--base origin/main --base-config`) and pre-push (`--base origin/main`) |

Exit codes: `0` pass, `1` check violations, `2` unjudgeable run (failing tests, bad config or
trace JSON, forbidden ignore or narrowed test invocation, or failed self-check).

## What the files look like

Neither file format promises compatibility before raison 1.0.

`behaviors.toml` (canonically sorted by primary target, then ID):

```toml
[behaviors."booking.pricing.rejects_zero_nights"]
summary = "booking fails when the stay has zero nights"
test = "tests/test_booking.py::test_rejects_zero_nights"
targets = ["src/booking/pricing.py"]
layer = "unit"
```

`raison.toml` (repo config and ceilings):

```toml
source = ["src"]
tests = ["tests"]
ignore-tests = ["tests/fixtures"]
registry = "behaviors.toml"
cli-commands = ["mypkg"]
clear-caches = true

[ceilings]
max-cli-behaviors = 80
max-unverified-behaviors = 4
max-behaviors = 500
max-cases = 700
# max-test-source-ratio = 2.0
```

## Implementation shape

- **Rust workspace (`crates/raison-core/`, `crates/raison-lang-python/`, `crates/raison-langs/`,
  `crates/raison-cli/`):** owns config/TOML and trace-JSON parsing, Git `merge-base` loading,
  formatting, scaffolding, pure verification, ceiling exemptions, and reporting — with no test
  runner orchestration.
- **Thin Python runtime plugin (`crates/raison-lang-python/runtime/`):** Python 3.12+ `pytest11`
  plugin (`--raison-trace=<file>`) using `sys.monitoring` for in-function tracing, phase/fixture
  attribution, pre-deselection collection, ignore/narrowing guards, a child `sitecustomize.py`
  subprocess shim, and `xdist` shard merging into one versioned trace JSON file.
- **First version:** Python 3.12+ projects only; other languages plug in by implementing the
  lightweight language seam and emitting the same versioned trace JSON format.
- **Not goals:** wrapping or replacing your test runner, writing tests, proving semantic redundancy
  mechanically, replacing coverage tools, deleting tests automatically, or running LLMs in CI.

## Why this direction (evidence)

Five CI experiments on `justmatias/rulepack` tested draft 8 and deterministic alternatives before
settling on Option C (nearly all labels came from blind multi-model agents, not the owner):

| Experiment | Result | Takeaway |
|---|---|---|
| **1. Mechanical breaks (Lite + wider)** | 32.6%–36.6% precision (target 85%); 26/31 false alarms proven by execution | Missing a unique mechanical break does not prove redundancy |
| **2. Author-supplied bug patches** | 55.6% precision with 3 LLM judges; 7/15 redundant tests passed verification | Gameable in deterministic CI without an LLM judge |
| **3. Whole-suite `audit`** | Suggested deleting 60% of the suite at 67% precision | Same blind spot as Lite; unsafe to apply |
| **4. Option B heuristics & trace mechanics** | Per-PR caps blocked 11% of bloated PRs vs. 0%–40% clean; overlap/churn failed on `#679` and PR `#720`. Tracing: 44.7 s median, 156× `unit` vs. `cli` speed split, 0%–4.9% estimated refactor breakage, 1.05× → 2.08× ratio drift | Drop per-PR/overlap heuristics; keep repo-wide ceilings + `sys.monitoring` tracing |
| **5. Option A / C registry & blind agents** | ~52 s median verification; median 2–4 entries/PR; diligent agent hit 88.9% precision / 80.0% recall; gaming agent passed CI 5/5 and blind diff-only LLM review caught 60% at 60% precision | Registry + tracing work; anti-gaming unproven (ceilings were not exercised), so Option C adds `[ceilings]` + `CODEOWNERS` |

## Known trade-offs

- **Gaming below ceilings:** an agent can invent distinct summaries while under budget; mitigated by
  tight `[ceilings]`, canonical target-grouped diffs, and `CODEOWNERS` on `behaviors.toml`,
  `raison.toml`, `.github/workflows/`, and `conftest.py`.
- **Assertion cramming:** merging unrelated scenarios into one test function is not mechanically
  detectable; mitigated by registry review and existing complexity linters.
- **Live duplicates:** target liveness catches removed/moved code and zero-target tests, not live
  duplicates (16/17 deleted tests in `rulepack` PR `#720` still had live targets); duplicates are
  curbed by reading `behaviors.toml` upfront, ceilings, and review.
