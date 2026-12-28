# raison spec

**Status:** draft 9, 2026-12-27. Pivots from mutation-based redundancy proofs (draft 8) to a
trace-verified behavior registry with layer enforcement and repo-wide ceilings (Option C), after
five CI experiments on `justmatias/rulepack` disproved mutation and per-PR heuristic gates and
validated the registry's deterministic mechanics. Ready for review and refinement before product
code starts.

Sections marked **Decided** were settled by the project owner. **Proposed** is a starting point to
refine. **Open** needs an answer.

## Problem

Coding agents add tests far more often than they remove them. In `rulepack`:

- Between 2026-11-29 and 2026-12-24, 128 of the 198 commits that added or removed test functions
  only added them, and 10 only removed them.
- Across 275 merged PRs touching source or tests (up to PR #764), the test-to-source physical line
  ratio rose from **1.05×** (PR #69) to **2.08×** (PR #764, peaking at 2.12× at PR #717; 13,162
  test lines vs. 6,340 source lines across 503 test functions).
- Agents frequently exercise minor edge cases through slow CLI subprocesses (~1,045 ms median)
  instead of fast unit tests (~6.7 ms median), and duplicate existing tests living in other
  folders.
- When code changes, nobody can say which tests protect which behaviors or which tests lost their
  purpose.

## What raison does (Decided)

raison maintains an explicit, trace-verified map of **what every test protects** (`behaviors.toml`)
and enforces it in a single deterministic CI pass, paired with **repo-wide ceilings** on slow,
unverified, and total behaviors.

Instead of trying to prove mathematically that an individual test is redundant — which our
experiments showed is not achievable deterministically — raison changes the workflow and incentives:

1. **Every test declares one behavior in `behaviors.toml`.** Coding agents read the compact
   registry before adding tests, curbing accidental cross-folder duplication and making every
   test's purpose explicit.
2. **CI verifies every link deterministically via execution tracing.** One traced suite run checks
   that no test is unlinked or silently deselected, no behavior is orphaned, every executed test
   reaches its declared source target(s) during `call` phase, and declared execution layers
   (`unit`, `tool`, `cli`) match what actually ran.
3. **Repo-wide ceilings cap long-term drift and slow-test cost.** Once the suite approaches its
   ceiling (`max-cli-behaviors`, `max-unverified-behaviors`, `max-behaviors`, `max-cases`, or
   `max-test-source-ratio`), an agent cannot pass CI by adding another entry — it must consolidate,
   delete a stale behavior, or move a slow CLI test down to a fast unit test.

| Command | Question | Runs | Result |
|---|---|---|---|
| `raison init` | What does the existing suite protect today? | Once on onboarding | Scaffolds `behaviors.toml` and `raison.toml` from a traced run |
| `raison fmt` | Is `behaviors.toml` in canonical order? | Locally | Sorts `behaviors.toml` deterministically |
| `raison trace` | Which source targets and subprocess layers does each test reach? | Locally / debugging | Prints per-test targets, layer, and runtime |
| `raison check` | Does the suite match `behaviors.toml`, layer rules, and repo ceilings? | On every PR in CI (and pre-push) | Blocks on violations (exit `1`) |

Principles:

- **Deterministic CI with no LLM.** Given a deterministic test suite, the same commit produces the
  same verdict; needs no API keys, secrets, or write access, and works on fork PRs.
- **No source rewriting.** Tracing uses runtime instrumentation (`sys.monitoring` in Python 3.12+),
  never mutating user source or test files. (`raison init` and `raison fmt` write only `raison.toml`
  and `behaviors.toml`; `raison check` and `raison trace` never write to the repository tree.)
- **Fast enough for every PR.** One traced suite run (~45–80 s on `rulepack`), not hours of
  mutation search.
- **Never modifies or deletes tests automatically.** raison reports violations; the author (agent
  or human) decides what to consolidate or remove.
- **Honest division of labor.** Deterministic CI enforces bindings, liveness, exact layer honesty,
  canonical ordering, and macro ceilings; semantic review of whether a newly added entry below the
  ceiling is worth keeping stays with the compact `behaviors.toml` diff (median 2–4 entries per PR)
  and `CODEOWNERS`.

**Not goals:** writing tests, proving semantic redundancy mechanically, replacing line/branch
coverage tools, or running LLMs in CI.

## First version (Decided)

`raison init`, `raison fmt`, `raison trace`, and `raison check` for Python projects, with raison
written in Rust and a thin Python runtime plugin.

Left out until a real case needs them:

- other target languages (Rust, TypeScript, etc.)
- per-PR test-growth ratio gates (disproven in CI; see [Evidence behind the pivot](#evidence-behind-the-pivot))
- mutation/break search (`Lite` / `audit` from draft 8)
- automatic test deletion or rewriting
- JSON / SARIF output

## Who reads the report (Decided)

- **Coding agents writing or babysitting a PR:** every violation names the exact test, behavior ID,
  target, layer, or ceiling that failed and what action clears it.
- **Humans reviewing the PR:** `behaviors.toml` gives a compact, sorted plain-English diff of every
  protection added or removed (median 2–4 entries per PR, ~5 lines per entry), grouped by primary
  target module so related behaviors sit adjacent in diffs.
- **Ceiling governance:** in CI (`--base-config`), `[ceilings]` is read from `base`, so an agent
  cannot exceed and raise a ceiling in the same PR. Preventing a separate agent-authored PR from
  bumping `[ceilings]` relies on `CODEOWNERS` over `raison.toml`, `behaviors.toml`, and CI
  workflows.

## Terms

| Term | Meaning |
|---|---|
| **Behavior** | One plain-English protection declared in `behaviors.toml` with a unique dotted ID, one-line summary, bound test function, target source path(s), and declared layer |
| **Registry** | `behaviors.toml` at the repository root — the living index of every behavior the test suite protects |
| **Binding** | The 1-to-1 link between a behavior entry and a collected test function (`path/to/test_file.py::test_fn` or `path/to/test_file.py::TestClass::test_method`, POSIX relative path) |
| **Target** | A repository-relative POSIX path to a source module (or `path:qualname`) under `source` whose function/method code the bound test executes during its `call` phase |
| **Layer** | Execution cost tier verified from subprocess tracing: `unit` (0 subprocesses in `call`, 0 project CLI launches in `call` or any fixture it depends on), `tool` (external tools like `git` or `ast-grep` in `call`, 0 project CLI launches in `call` or fixtures), or `cli` (launches a project CLI subprocess in `call` or any fixture it depends on) |
| **Trace** | Per-test record of reached in-function source code, subprocess calls (attributed by phase and fixture dependency), outcomes, and durations |
| **Ceiling** | A repo-wide cap configured under `[ceilings]` in `raison.toml` (`max-cli-behaviors`, `max-unverified-behaviors`, `max-behaviors`, `max-cases`, and/or `max-test-source-ratio`) |

## Registry format (`behaviors.toml`, Proposed)

A canonically sorted TOML file committed in the repository (and recommended for `CODEOWNERS`):

```toml
[behaviors."booking.pricing.rejects_zero_nights"]
summary = "booking fails when the stay has zero nights"
test = "tests/test_booking.py::test_rejects_zero_nights"
targets = ["src/booking/pricing.py"]
layer = "unit"

[behaviors."booking.pricing.applies_weekend_rate"]
summary = "pricing applies the weekend multiplier for each weekend day"
test = "tests/test_booking.py::TestPricing::test_applies_weekend_rate"
targets = ["src/booking/pricing.py"]
layer = "unit"
cases = 3

[behaviors."cli.book.writes_confirmation"]
summary = "book command writes a confirmation file for a valid booking"
test = "tests/test_cli.py::test_book_writes_confirmation"
targets = ["src/booking/cli.py"]
layer = "cli"
```

Optional fields on a behavior entry:

- `cases = N` (required when `N > 1`, omitted when `N == 1`): exact number of collected parametrize
  cases for that test function.
- `platforms = ["win32"]`: Python `sys.platform` values where the test runs; skips on other
  platforms are reported as `not-verified (platform)` instead of failing.
- `allow-skip = "..."`: explicit reason for environment-, capability-, or version-conditional skips
  (such as missing symlinks, `skipif(sys.version_info < ...)`, module-level `pytest.importorskip`,
  or `xfail(run=False)`). Skipped runs are reported as `not-verified (skipped)`.
- `deselected = true`: marks a test function with one or more cases intentionally excluded by
  `test-command` or `addopts` (for example `@pytest.mark.slow` under `-m "not slow"`). Deselected
  cases are reported as `not-verified (deselected)`.
- `no-target-reason = "..."`: required whenever `targets = []` (e.g., packaging or constant-only
  tests that execute no function under `source` during `call`, or unverified entries).

Canonical ordering:

- Entries are sorted by `(targets[0] if targets else "~", behavior_id)` so behaviors protecting the
  same primary source module always sit adjacent in diffs, and zero-target entries group at the
  end. `raison fmt` rewrites `behaviors.toml` into this exact order; `raison check` enforces it.
- Ceilings live exclusively in `raison.toml`, never in `behaviors.toml`.

## Deterministic CI checks (`raison check`, Proposed)

`raison check` executes **one** traced pytest run configured by `test-command`, passing the `tests`
paths from `raison.toml` (with `ignore-tests` excluded).

- **Pre-deselection collection in the plugin:** the runtime plugin hooks
  `pytest_collection_modifyitems` (before marker/keyword filtering), `pytest_deselected`, and
  `pytest_collectreport` inside that same pytest run, recording every collected test function,
  case count, and collection-skipped test file — including tests deselected by `addopts` or
  `PYTEST_ADDOPTS` (`-m`, `-k`). The plugin checks pytest's effective ignore options
  (`config.getoption("ignore")`, `config.getoption("ignore_glob")`, and `collect_ignore` /
  `collect_ignore_glob` in `conftest.py`): any ignore entry outside `ignore-tests` in
  `raison.toml`, or restricting pytest to a subset of `tests`, is rejected with exit `2`.
- **Failing / errored tests:** if any test fails or errors during `setup`, `call`, or `teardown`
  (including strict `xpass`), the run is unjudgeable: `raison check` exits `2`, names the failing
  tests, and emits no registry verdicts.
- **`xfail` and reruns:** expected failures that execute (`xfail` with `run=True`) and non-strict
  `xpass` are verified like passing tests. `xfail(run=False)` never executes test code and is
  treated as a skip (requires `allow-skip`, reported as `not-verified (skipped)`). When a rerun
  plugin is active, only the final attempt's trace counts.
- **Self-check:** if at least one non-skipped test executed and zero source functions under
  `source` were traced across the entire suite, exit `2` (tests are loading installed code outside
  `source`).

When the suite passes, `raison check` enforces seven deterministic checks (any violation exits `1`):

1. **No unlinked or silently deselected tests (`unlinked-test`, `deselected-test`,
   `unexpected-deselected`).** Every test function collected before deselection must appear in
   `behaviors.toml`. A test function with one or more cases deselected by `test-command` or
   `addopts` fails as `deselected-test` unless its entry declares `deselected = true`. With
   `deselected = true`, any executed cases are verified for targets and layer, deselected cases are
   reported as `not-verified (deselected)`, and only functions with zero executed cases count
   toward `max-unverified-behaviors` (all functions still count toward `max-behaviors` and
   `max-cases`). A test marked `deselected = true` that had zero cases deselected fails as
   `unexpected-deselected`.
2. **No orphaned behaviors (`orphaned-behavior`).** Every entry in `behaviors.toml` must map to a
   test function present in pre-deselection collection, or to a test file skipped during collection
   (`pytest.skip(allow_module_level=True)` / `pytest.importorskip`, handled under check 4).
   Deleting or renaming a test without updating `behaviors.toml` fails CI.
3. **1-to-1 cardinality, case count, and summary uniqueness (`duplicate-test-binding`,
   `case-count-mismatch`, `duplicate-summary`, `empty-summary`).**
   - Each test function binds to at most one behavior entry.
   - `cases` must match the pre-deselection collected case count for that function (defaults to `1`;
     not checked for collection-skipped test files, where pytest cannot collect cases).
   - Behavior IDs and normalized summaries (lowercased alphanumeric words) must be unique and
     non-empty.
4. **Skip honesty (`unexpected-skip`).**
   - A test skipped on a platform excluded by `platforms` (including a collection-skipped test file)
     is reported as `not-verified (platform)`.
   - A test skipped with `allow-skip` (including collection-skipped files and `xfail(run=False)`) is
     reported as `not-verified (skipped)`.
   - Any other skipped test — including a single skipped case of a parametrized function whose
     entry lacks `allow-skip` and a `platforms` list excluding the current platform — fails CI as
     `unexpected-skip`.
   - When a parametrized function has some cases execute and some skip, and its entry declares
     `platforms` excluding the current platform (reported `not-verified (platform)`) or
     `allow-skip` (reported `not-verified (skipped)`), the executed cases are verified for targets
     and layer. When all cases of a function are skipped (or its test file was collection-skipped),
     it skips liveness and layer checks and counts toward `max-unverified-behaviors`.
5. **Target liveness (`missing-target`, `unreached-target`, `missing-no-target-reason`,
   `unexpected-targets`).**
   - Applies to every test function with at least one executed case.
   - Every declared `target` must exist at its repository-relative POSIX path under `source` and be
     executed inside a function/method (not module-level import code) during `call` phase by at
     least one executed case of the bound test function.
   - If `targets = []`, `no-target-reason` is required, and an executed test fails as
     `unexpected-targets` if it actually executes source functions during `call`.
6. **Exact layer honesty (`layer-mismatch`).** Applies to every test function with at least one
   executed case. Observed layer is the most expensive layer observed across its executed cases
   (`unit < tool < cli`):
   - `cli`: any child Python process launched in `call` **or in any fixture the test depends on**
     (regardless of fixture scope — function, class, module, or session) executes a function under
     `source` (observed by the child shim), **or** any subprocess in `call` or a depended-on
     fixture matches `cli-commands` (executable basename in `cli-commands`, or `python* -m <pkg>`
     where `<pkg>` or its top-level package is in `cli-commands`).
   - `tool`: not `cli`, and at least one external subprocess (`git`, `ast-grep`, etc.) spawned
     during `call` phase. (External tool setup in fixtures stays exempt.)
   - `unit`: not `cli` and 0 subprocesses in `call` phase.
   - Declared `layer` must **equal** observed `layer` (both under-declaring and over-declaring fail
     CI), so ceilings count true observed layers for every executed test while unverified entries
     are bounded separately by `max-unverified-behaviors`.
7. **Canonical ordering (`unsorted-registry`) & repo-wide ceilings (`ceiling-exceeded`).**
   - `behaviors.toml` must match canonical sort order.
   - Active ceilings (from `base` under `--base-config`, else working tree) are checked against:
     - `cli` behaviors ≤ `max-cli-behaviors`
     - unverified behaviors (entries with 0 executed cases: `deselected = true`, platform-skipped,
       or `allow-skip` with all cases skipped) ≤ `max-unverified-behaviors`
     - total behaviors ≤ `max-behaviors`
     - total collected cases ≤ `max-cases`
     - test-to-source physical `.py` line ratio ≤ `max-test-source-ratio` (counting all physical
       lines in `.py` files under `tests` excluding `ignore-tests`, divided by all physical lines
       in `.py` files under `source`).
   - **Delta exemption when already over ceiling:** when `--base <ref>` is set and `base` already
     exceeded a ceiling (for example after two parallel PRs merged), a PR passes that ceiling if it
     does not increase the metric relative to `base` (delta ≤ 0). For `max-unverified-behaviors`
     (which is platform-dependent because environment/symlink skips vary by OS), the `base`
     unverified count is computed without running `base` code as the number of `base`
     `behaviors.toml` entries that (a) already declare `deselected = true`, `allow-skip`, or a
     `platforms` list excluding the current OS **in `base`**, and (b) whose bound test is still
     present in the current run (collected, or in a collection-skipped file) with zero executed
     cases. (Known limit: a `base` entry that already carried `allow-skip` and executed on this OS
     on `base`, but that the PR causes to skip unconditionally, is still counted as unverified in
     `base`.)
   - **Source-shrinking exemption for `max-test-source-ratio`:** whenever `--base <ref>` is set
     (with or without `--base-config`), a PR that deletes net source lines (`source_net < 0`)
     without adding net test lines (`test_net <= 0`) passes `max-test-source-ratio` even if
     shrinking source pushes the ratio over the ceiling for the first time (for example 1.99× →
     2.02×).

## Traceability (Decided behavior, Proposed mechanics)

- **Zero-rewrite tracing (`sys.monitoring`).** On Python 3.12+, the runtime pytest plugin enables
  `sys.monitoring` (`LINE` events) scoped strictly to files under `source`, immediately returning
  `sys.monitoring.DISABLE` for code outside `source`. Only frames inside functions/methods
  (`co_name != "<module>"` and not class-body execution) count as reached targets, preventing
  import-order nondeterminism across `xdist` workers and bare-`import` liveness gaming.
- **Phase & fixture attribution.** Wraps `pytest_runtest_setup`, `pytest_runtest_call`,
  `pytest_runtest_teardown`, `pytest_fixture_setup`, and `FixtureRequest.getfixturevalue` as
  hookwrappers/hooks, maintaining an active fixture stack. Any project CLI launch occurring inside
  a fixture (function, class, module, or session scope) is recorded against every enclosing active
  fixture's identity and attributed to **every** test that depends on that fixture — whether
  statically via `item.fixturenames` or dynamically via `request.getfixturevalue` (merged across
  `xdist` workers by fixture identity). Shared module/session and dynamic fixtures therefore
  produce the same `cli` layer verdict regardless of test order, selection, or worker count.
- **Cache clearing.** Clears `cache_clear()` caches (such as `functools.lru_cache`) on loaded
  modules under `source` before `setup` and before `call`, unless `clear-caches = false` in
  `raison.toml`.
- **Subprocess tracking.** Hooks `subprocess.Popen.__init__` during `setup`, `call`, and fixture
  execution to record spawned commands and inject a `sitecustomize.py` shim via `PYTHONPATH` (plus
  `RAISON_TEST_ID`, `RAISON_PHASE`, `RAISON_FIXTURE_ID`, `RAISON_SOURCE_ROOT`, `RAISON_CHILD_DIR`).
  When a child Python process executes any function under `source`, the parent test (or fixture)
  records both the reached targets (in `call`) and `cli` layer classification (in `call` or
  fixtures).
- **Parallel runs (`pytest-xdist`).** Tracing activates inside workers only (not the controller)
  and merges per-worker, per-fixture, and child-process JSON traces deterministically.
- **Determinism.** Always sets `PYTHONHASHSEED=0`.

## Scaffolding (`raison init`, Proposed)

`raison init` runs one traced suite pass (including pre-deselection collection) and writes
`raison.toml` and `behaviors.toml`:

- Refuses to overwrite an existing `behaviors.toml` or `raison.toml` unless `--force` is passed.
- **Behavior ID generation:** deterministic dotted ID derived from the test file's relative path
  (dropping `tests/` prefix and `test_` stems), enclosing `Test*` class chain, and function name
  (dropping `test_` prefix); collisions get `_2`, `_3`, ... suffixes.
- **Target selection (high-IDF):** for each executed test function, picks up to 2 reached `source`
  modules sorted by `(is_init_file, doc_freq, path)` — preferring non-`__init__.py` modules reached
  by the fewest test functions in the suite, breaking ties alphabetically. Executed tests reaching
  no source functions get `targets = []` and `no-target-reason = "TODO: no source functions reached"`.
- **Deselected & skipped tests:**
  - Tests with one or more cases captured by `pytest_deselected` are emitted with `deselected = true`;
    if some cases executed, observed `targets` and `layer` are kept, otherwise `targets = []`,
    `no-target-reason = "deselected by test-command"`, and `layer = "unit"`.
  - Tests with one or more skipped cases (or whose file was collection-skipped) are emitted with
    `allow-skip = "TODO: skipped during init"`; if some cases executed, observed `targets` and
    `layer` are kept, otherwise `targets = []`, `no-target-reason = "TODO: skipped during init"`,
    and `layer = "unit"`.
  - Entries with zero executed cases count toward `max-unverified-behaviors`, which `init` sets
    from the observed count, so an immediate `raison check` on the same machine passes with 0
    errors.
- **Summary generation:** converts test function names into plain English; when two functions
  produce the same normalized summary, disambiguates by appending the enclosing class name (if
  any), then the relative test file stem, then a numeric suffix (`(2)`, `(3)`, ...).
- **Initial ceilings:** sets `max-cli-behaviors`, `max-unverified-behaviors`, `max-behaviors`, and
  `max-cases` from observed counts (see Open question 2 on headroom vs. strict ratchet).

## Command line (Proposed)

```text
raison init [--force]                           scaffold behaviors.toml and raison.toml from a traced run
raison fmt                                      sort behaviors.toml into canonical order
raison trace                                    print traced targets, layer, and runtime per test
raison check                                    verify behaviors.toml, layers, ordering, and ceilings
raison check --base origin/main                 also print behavior diff, notices, and base exemptions
raison check --base origin/main --base-config   CI mode: enforce [ceilings] from merge-base(base, HEAD)
```

Flag combinations for `raison check`:

| Flags | Config & ceilings source | Diff, notices & exemptions |
|---|---|---|
| *(none)* | Working tree `raison.toml` (all keys) | None; no base-relative delta or source-shrinking exemptions |
| `--base <ref>` | Working tree `raison.toml` (all keys) | Prints added/removed/changed behaviors + notices on edits to `raison.toml`, `conftest.py`, pytest config, and `.github/workflows/**`; enables already-over-ceiling delta and source-shrinking exemptions against `merge-base(<ref>, HEAD)` |
| `--base <ref> --base-config` | `[ceilings]` from `merge-base(<ref>, HEAD):raison.toml`; all other keys from working tree | Same diff, notices, and exemptions + prominent notice when `[ceilings]` or any `raison.toml` key changed; first-PR onboarding uses PR ceilings with a notice if `raison.toml` is absent on `base` |
| `--base-config` *(without `--base`)* | Invalid — exit `2` | — |

| Exit code | Meaning |
|---|---|
| `0` | Suite passed and all registry, liveness, layer, ordering, and ceiling checks passed |
| `1` | Suite passed, but one or more check violations were found |
| `2` | Unjudgeable: failing/errored test(s), invalid flags/config/TOML, forbidden test-command filter, failed self-check, or broken environment |

Example report:

```text
notice            PR modifies raison.toml (enforcing base ceilings: max-cli-behaviors = 80)
behaviors-diff    +2 added, -1 removed, ~0 changed

unlinked-test     tests/cli/init/test_layout.py::test_init_writes_only_config
                  add an entry to behaviors.toml or remove the test

orphaned-behavior cli.init.layout.init_runs_post_lint
                  bound test no longer exists; remove the entry from behaviors.toml

missing-target    cli.init.layout.init_leaves_layout_as_it_is
                  target src/pkg/init/poe.py no longer exists; update targets or remove stale test

layer-mismatch    tests/cli/hook/test_stop.py::test_stop_warns_on_timeout
                  declared layer = "unit", observed "cli" (child executed src/pkg/cli/app.py)

ceiling-exceeded  cli behaviors: 82 / 80 (base was 80; max-cli-behaviors)
                  consolidate existing cli behaviors or move new cases to unit/tool

summary           434 behaviors (82 cli, 118 tool, 234 unit), 2 not-verified (platform),
                  5 violations, traced in 51.4s
```

## Configuration (Decided mechanics, Proposed schema)

`raison.toml` at the repository root:

```toml
source = ["src"]
tests = ["tests"]
ignore-tests = ["tests/fixtures"]
registry = "behaviors.toml"
test-command = ["python", "-m", "pytest", "-m", "not slow"]
cli-commands = ["mypkg"]
clear-caches = true

[ceilings]
max-cli-behaviors = 80
max-unverified-behaviors = 4
max-behaviors = 500
max-cases = 700
# max-test-source-ratio = 2.0
```

- **Why `--base-config` reads only `[ceilings]` from `base`:** reading `source`, `test-command`, or
  `cli-commands` from `base` would deadlock any PR that renames `src/` or updates its test runner.
  Non-ceiling edits still emit a prominent notice and should be protected by `CODEOWNERS`.
- **Raising a ceiling intentionally:** open a small, `CODEOWNERS`-approved PR that updates
  `[ceilings]` in `raison.toml` without adding behaviors. It passes under `--base-config` (delta =
  0) and raises the ceiling for subsequent PRs once merged.
- **Recommended `CODEOWNERS`:** `raison.toml`, `behaviors.toml`, `.github/workflows/`, and
  `conftest.py`.

## Where it runs (Decided)

- **CI (first).** Runs on every PR with `raison check --base origin/main --base-config`. Needs no
  secrets, no LLM, and no write access. Blocks merges (exit `1`) once onboarded.
- **Pre-push (second).** Runs `raison check --base origin/main` locally before pushing (passing
  `--base` so pushes aren't blocked when `main` is temporarily over a ceiling).

## Shape (Decided)

Start fresh, with no dependency on BeTell, test-reducer, or prune-tests, and no copied code. Rust
is preferred and Python is the fallback. The repository is a Cargo workspace that isolates a
language-agnostic core (`crates/raison-core/`), one crate per target language
(`crates/raison-lang-python/`), and a thin runtime plugin
(`crates/raison-lang-python/runtime/`). [`.ael/`](../.ael) holds the crates, their responsibilities,
and the seams between them (see [ARCHITECTURE.md](../ARCHITECTURE.md)).

Compared to draft 8, the architecture drops the AST break rewriter, scratch-copy mutation pool, and
witness scheduler. Rust owns config/TOML parsing, git base-ceiling loading, registry validation,
formatting, ceiling enforcement, and reporting; the thin Python plugin runs `sys.monitoring`
tracing and emits per-test JSON records.

## Evidence behind the pivot

Five CI experiments on `justmatias/rulepack` tested draft 8 and deterministic alternatives before
choosing Option C (all labels except Pilot Run 1 were produced by blind multi-model agents, not the
project owner):

| Experiment | What was tested | Key measured results | Verdict |
|---|---|---|---|
| **1. Mechanical breaks (Step 1 + wider breaks)** | Draft 8 Lite across 21 PRs (80 cases, 46 flags) + 14 added mutation operators | **32.6%** actionable precision (**36.6%** with wider operators) vs. 85% target; 26/31 false alarms proven by execution; half were non-mechanical bugs (locks, `--relative`, negative guards, CRLF) | **Fail** — absence of a unique mechanical break does not prove redundancy |
| **2. Author-supplied bug patches** | Blind authors wrote 1 bug patch per flagged test; CI verified uniqueness; 3 LLMs judged plausibility | **55.6%** precision with 3 LLM judges (19/41 judge agreement); authors produced verified passing patches for 7/15 `right` flags (including 1-line edits like `return 0 -> raise SystemExit(0)`) | **Fail** — gameable in deterministic CI; plausibility requires LLM judgment |
| **3. Whole-suite `audit`** | Whole-suite break search on `51904227` (620 cases, 4,237 breaks, 20 CI shards) | Suggested deleting **259 of 430 tests (60%)**; **67%** precision on 30 sampled suggestions (95% upper bound 81%) | **Fail** — unsafe to apply; same blind spot as Lite |
| **4. Deterministic Option B heuristics & Option A mechanics** | Per-PR growth budgets (239 PRs), runtime/subprocess caps, `base`-pass, line overlap, git churn, dead-code callers across Step 1, `#679`, and PR `#720`; plus `sys.monitoring` tracing, layer timing, registry churn, and 5 refactor commits | Per-PR growth caps blocked **1/9 (11%)** Step 1 PRs with `right` flags vs. **0%–40%** of clean PRs (40%, 20%, 10%, 20%, 0% across five rules); `base`-pass **30%** precision; `0 unique lines + CLI subprocess` had **0/13** `right` flags (justifying `max-cli-behaviors` by **runtime cost**, not duplication); overlap/churn failed on `#679` (`1.000` vs. `1.000` containment) and PR `#720`. **Confirmed:** ratio rose `1.05× -> 2.08×` (peak `2.12×`); full trace ran in **44.7 s median** (max 73.7 s); **156×** layer gap (`6.7 ms` unit / `72.7 ms` tool / `1,045.1 ms` cli); median **2 entries/PR** across last 100 PRs (4 among test-touching PRs; p90 = 18–22, max = 84); estimated **0.0%–4.9%** single-module target breakage across 5 refactors (surviving node IDs, random reached module) | **Option B per-PR/pruning gates fail**; repo-wide ceiling + Option A mechanics pass |
| **5. Option A / C behavior registry & blind-agent tests** | Prototype `behaviors.toml` + `verify_registry` across 5 Step 1 PRs (31 cases, 10 `right` duplicate items), PR `#720` forensics, plus blind diligent, diff-author, and gaming agents (prototype counted import-time lines and ranked `dispatcher.py`/`application.py` as boilerplate) | 5 of 6 baselines passed pytest (PR `#720`'s parent had 1 unrelated failing test on Linux that passed on Windows) and all 10 Phase 2 runs verified cleanly (**~52 s median**, max **78.3 s**); prototype caught 24–34 orphans + 16–26 missing targets on feature-removal PRs (44 and 59 total entry edits). On PR `#720`'s parent, **16 of 17** later-deleted tests still had live targets (1 had `targets = []`; 6 were `cli`) — confirming liveness catches removed code, not live duplicates. Diligent agent hit **8/9 (88.9%) precision / 8/10 (80.0%) recall** (20/21 useful kept). Diff-author proposed **6 behaviors (0 `cli`) vs. 31 cases** (useful-case coverage not separately verified). Gaming agent passed CI **5/5**; 3 LLM reviewers reading only the `behaviors.toml` diff flagged **6/10 (60%)** `right` duplicates at **6/10 (60%)** precision (4/21 useful wrongly flagged); ceilings were not exercised | **Mechanics & diligent workflow pass; anti-gaming unproven** — requires Option C ceilings + `CODEOWNERS` |

## Build order (Proposed)

Nothing starts without the owner's go-ahead. Each step ends in a verifiable check before the next
begins.

| Step | Delivers | Done when |
|---|---|---|
| 1. Spec & architecture sync | Resolved Open questions below plus synced `README.md`, `AGENTS.md`, `ARCHITECTURE.md`, and `.ael/` — retiring/updating draft 8 `.ael/` items (`constraint.warn_only`, `invariant.user_tree_never_mutated`, `assumption.inline_switching_suffices`, `inline_break_switching`, `reason_for_each_test`, `two_runner_adapters`, `thin_runtime`, and break-related wording in `interface.language` and components) with explicit owner approval per `AGENTS.md` | Owner approves the updated `.ael/` spec and crate seams |
| 2. Python tracing plugin & `raison trace` | `sys.monitoring` in-function tracer with phase + fixture-dependency attribution (including `getfixturevalue`), cache clearing, child-process shim, exact `unit`/`tool`/`cli` layer classification, pre-deselection collection (plus effective ignore checks), and self-check | Reproduces the `unit`/`tool`/`cli` split and target traces on `rulepack` (Linux and Windows, single-process and `pytest-xdist`) in <90 s, plus synthetic `xdist` tests proving deterministic `cli` attribution through shared module-scoped and `getfixturevalue` fixtures |
| 3. Registry engine, `raison init`, & `raison fmt` | `behaviors.toml` parser/canonical writer, `raison fmt`, and `raison init` scaffolding (deterministic IDs, high-IDF targets, partial/full deselected & skipped handling, summary disambiguation, refusal on existing files without `--force`) | Unit & integration tests verify `raison init` on `rulepack` produces valid, canonically sorted TOML binding every pre-deselection test with unique IDs and summaries, `raison fmt` is idempotent, and existing files are never overwritten without `--force` |
| 4. Verifier & ceilings (`raison check`) | All seven deterministic checks, `--base` / `--base-config` flag matrix, already-over-ceiling delta & source-shrinking exemptions, notices, and exit codes `0`/`1`/`2` | `raison init` followed by `raison check` exits `0` on a passing `rulepack` commit; replayed against committed base `behaviors.toml` fixtures generated under this spec's rules: `03a0856528` catches 24 orphans + 24 missing targets, `dbc0bc7229` catches 34 orphans + 10 missing + 3 unreached targets (re-verified on Linux alongside Windows), `565c628074~1` on Linux exits `2` (refusing to judge a failing suite) and once that unrelated failing test passes or is deselected, `raison init` emits `targets = []` with `TODO` `no-target-reason` for `test_lock_writes_lf_line_endings_when_run_on_any_platform` (and removing that reason fails `missing-no-target-reason`); synthetic tests verify layer mismatch (including module-scoped & `getfixturevalue` CLI fixtures under `xdist`), unexpected skip, module-level skip, `xfail(run=False)`, partial/full deselected test, `addopts`/`conftest.py` ignore rejection, unsorted registry, and ceiling delta / source-shrinking exemptions |
| 5. CI & pre-push onboarding | GitHub Action usage and pre-push hook (`raison check --base origin/main`) | Runs in CI on `raison` itself and `rulepack` within budget |

## Known risks

| Risk | Plan |
|---|---|
| **Adversarial gaming below the ceiling.** A coding agent can invent distinct-sounding summaries in `behaviors.toml` to keep redundant tests while below ceilings (measured: 5/5 gaming PRs passed CI; 3 LLM reviewers on diff-only caught 60% at 60% precision) | Pair `behaviors.toml` with tight repo-wide `[ceilings]`, enforce canonical target-grouped ordering so siblings sit adjacent in diffs, and protect `behaviors.toml`, `raison.toml`, `.github/workflows/`, and `conftest.py` with `CODEOWNERS` |
| **Assertion cramming.** Under `max-behaviors` and `max-cases`, an agent can merge five unrelated scenarios into one large test function with 20 assertions | Not mechanically detectable by raison; mitigated by `behaviors.toml` summary review and existing test linters (e.g., ruff complexity / statement limits) |
| **Target liveness does not catch live duplicates.** On PR `#720`'s parent, 16 of 17 later-deleted tests still reached live modules | Expected limit: liveness catches removed/moved code and zero-target tests; live duplicates are prevented upfront via the registry map and bounded by ceilings + review |
| **Cache clearing breaks fixture-populated `@lru_cache`.** Clearing `cache_clear()` before `call` can break tests whose fixture intentionally primes a cached singleton | Configurable via `clear-caches = false` in `raison.toml`; surface clearly when tests fail under tracing |
| **Subprocess & child-tracing blind spots.** `os.system`, `os.posix_spawn`, `os.exec*`, `multiprocessing` children, children run with `python -I`/`-E`, a different Python version, a pre-existing `sitecustomize.py`, or a `SIGKILL` before `atexit` can bypass the `Popen` hook or child shim and produce false `unreached-target` or layer errors | Documented limits; `cli-commands` argv matching covers non-Python / isolated CLI launches; fail clearly with diagnostic hints |
| **Python < 3.12 compatibility.** `sys.monitoring` requires Python 3.12+ | Target Python 3.12+ first (matching `raison`'s runtime matrix); add a `sys.settrace` fallback only if a real user needs Python 3.11 |
| **Plain module-level dict caches.** Functions without `cache_clear()` can cache across tests and hide a target module on a later test | Documented limit; surface `unreached-target` clearly so the test or cache can be isolated |
| **Flaky or order-dependent tests.** `PYTHONHASHSEED=0` does not control random seeds or shared external state | Test-suite determinism remains the project's responsibility (configure seeds in `test-command`) |

## Open questions

1. **Target granularity (before Step 2):** Default to repository-relative module targets
   (`src/pkg/upgrade.py`) or function targets (`src/pkg/upgrade.py:choose_version`, slightly sharper
   staleness detection at slightly higher refactor churn)?
2. **Initial ceiling policy (before Step 3):** Should `raison init` set `[ceilings]` to exact
   observed counts (strict 1-in-1-out ratchet from day one) or add configurable headroom (e.g.
   +5%)? Should `max-test-source-ratio` be enabled by default alongside `max-cli-behaviors`?
3. **Informational overlap hints (optional):** Should `raison check` stay strictly binary
   (pass/fail on the seven checks), or also print a non-blocking hint when a newly added behavior's
   test has 100% line containment inside an existing test sharing the same primary target?
