# raison spec

**Status:** draft 8, 2026-12-26. Pilot-tested across five CI runs on 10 real rulepack PRs ([`results.md`](https://github.com/justmatias/raison/blob/test/pilot-prototype/experiments/pilot/results.md)) and approved after a 5-round independent spec review. Ready for Step 1 once the project owner gives the go-ahead; no product code until then. The earlier rulepack trial was stopped early and neither proved nor disproved the idea.

Sections marked **Decided** were settled by the project owner. **Proposed** is a suggestion not yet settled. **Open** needs an answer. What raison does and why is Decided. How it does it stays Proposed until the build step that tests it passes.

## Problem

Coding agents add tests far more often than they remove them. In rulepack, between 2026-11-29 and 2026-12-24, 128 of the 198 commits that added or removed test functions only added them, and 10 only removed them. The suite gets slower and harder to maintain, and nobody can say which tests matter.

## What raison does (Decided)

raison asks every test for its reason to exist: a small bug that this test catches and no other test does.

It has two modes:

| Mode | Command | Question | Judges | Runs | Result |
|---|---|---|---|---|---|
| **Lite** (the gate) | `raison check` | Does this new test deserve to be added? | Tests a PR adds (and new parametrize cases) | On each PR: CI first, then pre-push | Warns |
| **Full** (upkeep) | `raison audit` | Does this old test still deserve to stay? | The whole suite | On a schedule | Suggests deletions |

Lite judges only the PR's tests, but it still runs other tests: the whole suite once to build the trace, then the tests that share code with each break.

It uses two techniques together:

- **Traceability** records which break sites each test runs. It finds suspects.
- **Breaks** are small deliberate bugs. They show whether a test notices when that code is wrong.

Principles:

- A flag means no reason was found, not that the test is useless.
- raison suggests deletions and never makes them.
- It never changes the user's files. Breaks happen only in scratch copies.
- It uses no LLM.
- "Could not tell" is never reported as a pass or a flag.
- It stores nothing between runs until stored reasons arrive with upkeep.

**Not goals:** writing tests, measuring overall test quality, finding missing tests, or replacing coverage tools.

## First version (Decided)

Lite mode, for Python projects, with raison written in Rust.

Left out until a real case needs them:

- undoing the PR's own changes as a kind of break
- breaks in module-level code (constants, decorators, class bodies)
- block mode
- an exception list
- JSON output
- other languages
- warning when a PR deletes the only test catching a break (deferred until stored reasons exist)

## Who reads the report (Decided)

Mostly an agent that is babysitting the PR, so every line must say what was found and what can be done about it.

- If the agent disagrees with a flag, it explains why in the PR, where a human sees it.
- The agent cannot silence raison. There are no self-granted exceptions.

## Terms

| Term | Meaning |
|---|---|
| **Trace** | The map from each break site to the tests that reach it, split by `call` phase (for judged tests' relevant breaks) and all phases (so existing/base witnesses that assert in setup still count) |
| **Break** | One small change to the code, such as `>` to `>=` |
| **Relevant break** | A break inside a function or method that a judged test reaches during its `call` phase. Module-level lines have no relevant breaks in the first version |
| **Caught** | For a judged test: passes on healthy code, and with the break enabled during its `call` phase only, `setup` passes and `call` fails. For an existing or deleted base witness test: passes on healthy code and fails in any phase (`setup`, `call`, or `teardown`) with the break enabled |
| **Unique break** | A break that only one test catches (no other judged, existing, or deleted base-branch test catches it) |
| **Reason** | The unique break that justifies a test |
| **Surviving cover** | Coverage of a break by an existing test or by a new test that already earned `keep` or `replaces`. Deleted base-branch tests never count as surviving cover |
| **Twins** | New tests in a component that catch the exact same set of breaks not covered by any surviving test |

## Verdicts (Decided)

A verdict covers one test case (pytest node ID). In the report, cases of one test function are rolled up under the function when they all share a verdict.

| Verdict | Meaning | Flagged? |
|---|---|---|
| `keep` | Has a unique break, which is shown | No |
| `replaces` | No unique break, but it is the sole surviving catcher of at least one break that a deleted base-branch test caught (no existing, `keep`, or other judged test catches that break). Once a test earns `replaces`, it survives and counts as surviving cover for remaining tests | No |
| `duplicate` | Every break it catches is also caught by a surviving test (an existing test, or a new `keep` or `replaces` test). Lists the tests that cover them | Yes |
| `keep-one` | Twins (catching the exact same set of surviving-uncovered breaks, including twin replacements of a deleted test). Keep one of them | Yes, as one group |
| `keep-some` | New tests that overlap on surviving-uncovered breaks without being twins, where no test uniquely protects a break. Shows the smallest sets to keep, such as "keep `B`, or keep `A` and `C`" | Yes, as one group |
| `catches-nothing` | Has relevant breaks but catches none of them | Yes |
| `no-reason-yet` | Time ran out before every relevant break was tried, or an uncovered break is shared with another judged test that ended as `no-reason-yet` or `unknown`. Shows `"tried N of M breaks"` plus any shared-catch evidence so far | Warning, not a flag |
| `not-judged` | Has no relevant breaks (such as a check on YAML rules, packaging, or module constants), or caught zero `call`-phase breaks while its fixture setup reached other break sites (logic ran in setup) | No |
| `unknown` | Flaky, failing, or skipped on healthy code | No |

### Deciding a verdict (Decided)

raison decides each judged test's verdict in this order and stops at the first match:

1. **`unknown`** if the test is flaky, fails, or is skipped on healthy code.
2. **`not-judged`** if it has no relevant breaks.
3. **`keep`** if it has a confirmed unique break.
4. **`no-reason-yet`** if time ran out before every relevant break was tried. Every verdict below needs all of them tried.
5. **`not-judged` (logic ran in fixture setup)** if it caught no `call`-phase break and its fixture setup reached break sites not reached in `call` (avoids falsely flagging fixture-driven tests as `catches-nothing`).
6. **`catches-nothing`** if it caught no break.
7. **`duplicate` and `replaces` (fixed-point pass):** only surviving tests (existing tests and new `keep` / `replaces` tests) count as cover; deleted base-branch tests never count as surviving cover. Repeat until no test changes:
   - Mark a test **`duplicate`** if every break it catches has surviving cover.
   - Mark a test **`replaces`** if it catches at least one surviving-uncovered break that a deleted base-branch test caught and no other judged test (resolved or unresolved) catches. That test now survives and counts as surviving cover for the remaining tests. (Splitting one deleted test into two tests that cover disjoint breaks gives both `replaces`; a test covering `{1, 2}` paired with a test covering `{2}` where deleted `T` caught `{1}` marks the first `replaces` and the second `duplicate` of it.)
8. **`no-reason-yet` for unresolved overlaps:** group the remaining tests into connected components over their surviving-uncovered breaks. If any break in a component is also caught by a judged test that ended as `no-reason-yet` or `unknown`, mark every test in that component `no-reason-yet` â€” never flag a test when an unresolved partner may keep or drop it.
9. **`keep-one`** or **`keep-some`** for each remaining component (guaranteed to have at least 2 members). Twins on surviving-uncovered breaks are reported as `keep-one` (annotated with `(replaces <old test>)` when every break in the component was caught by deleted base tests). Other overlapping components are reported as `keep-some`, with the smallest sets of tests that still catch all surviving-uncovered breaks.

### Twins, overlaps and duplicates (Decided)

- Once a new test earns `keep` or `replaces`, it counts as a surviving test for the remaining judged tests. A second new test whose caught breaks are all also caught by that test is flagged `duplicate` of it, not `keep-one`.
- For `keep-one`, the agent, which knows why it wrote the tests, picks which to keep. The next run confirms the remaining test has its own reason.
- A new test that duplicates an existing test is flagged `duplicate`, and the existing one stays. When the new test is at least 5Ã— faster than every test covering it, the report adds a hint that swapping is a question for `audit`.
- A `duplicate` verdict is evidence, not proof. Two tests can catch the same breaks and still protect different behavior (such as a fast unit test overlapping a broad CLI test), so the report shows each covering test's file path and runtime.

### Tests the PR deletes (Decided)

When judging new tests, tests that the PR deletes still count, in their base-branch version. Without this, deleting an old test makes its replacement look unique.

- A base-branch test that fails on healthy PR code is ignored, because the behavior it checked has changed.
- If a base-branch test file cannot be imported against the PR's code (for example, because the PR removed a symbol it imported), skip that file and print a one-line notice in the report.
- **Execution (Proposed):** run the deleted tests from the base-branch versions of their files against the PR's `source`.

## How lite works (Proposed)

1. **Find the tests to judge.** Compare `merge-base(<base>, HEAD)` with the current working tree. Judge only newly added test functions and newly added parametrize cases, ignoring existing tests that were edited, renamed, or moved (see [Detecting a new test](#detecting-a-new-test-decided-behavior-proposed-mechanics)). If none were added, stop with success.
2. **Prepare scratch copies.** Copy tracked and working-tree repo files (excluding `.git`, `.venv`, and caches) to scratch folders, one per worker. Share the existing `.venv` read-only via `PYTHONPATH` (plus a scratch `.pth`/shim override for console scripts) and set `PYTHONDONTWRITEBYTECODE=1`.
3. **Write the breaks.** Write each `source` file in the scratch copies once, with every break built in inline and switched off (see [Switching breaks](#switching-breaks-proposed)).
4. **Self-check.** Switch on an obvious break and confirm that tests fail in the worker. When subprocess tests are observed or configured, also confirm a CLI subprocess fails on the break. If any check still passes, tests are loading code from elsewhere; stop with exit code 2.
5. **Trace.** Run the suite on healthy code with `PYTHONHASHSEED=0` and clear `cache_clear()` caches under `source` before every test (both before `setup` and before `call`). Record reached break sites tagged by phase (`call` vs `setup`/`teardown`) plus each test's full healthy duration for timeouts. Run the PR's deleted base-branch tests against healthy PR `source` to find which still count, skipping unimportable base files with a notice. Tests that fail or are skipped become `unknown`.
6. **Sort.** Mark tests with no relevant `call`-phase breaks as `not-judged`.
7. **Try breaks** within `time-limit` (which covers the break search only) for each remaining test, in priority tier order, going breadth-first across lines **within each tier** (one break per line in the tier before a second break on the same line, lowest total reaching-test runtime first):
   1. lines modified or added by the PR
   2. break sites that only judged tests reach
   3. shared break sites, ordered by lowest total healthy runtime of reaching tests first (`sum(duration)` rather than raw test count, so fast unit-test reachers are verified before slow subprocess reachers)
8. **For each break,** run the judged tests that reach it during `call` (including already-`keep` new tests) in the scratch folder's worker with caches cleared before each test and the break enabled **only during the `call` phase** (`setup` runs healthy; a judged test catches the break only if `setup` passes and `call` fails). Enforce a per-test timeout of `max(5s, 5 Ã— healthy_duration)`. If an unresolved judged test catches the break and no already-`keep` new test caught it, run the existing tests (and the deleted base-branch tests that still count) that reached the break in **any** phase (`setup`, `call`, or `teardown`) with the break active for the full protocol â€” trying witnesses already selected for that judged test first, fastest first, then remaining reachers fastest first â€” fanning large reacher sets across idle workers and checking `time-limit` between batches, stopping at the first witness that catches it.
9. **Confirm.**
   - Before marking a judged test `keep`, accepting a shared catch between judged tests (including an already-`keep` test catching a break alongside an unresolved test), or letting an existing/base witness trigger `duplicate` or `replaces`, confirm with a **broken run followed by a fresh healthy run** (never cache a prior healthy pass across breaks). If the post-break healthy run fails, verify healthy and broken each on a freshly restarted worker (leaving a clean worker afterwards), producing three distinct outcomes: **caught** (fresh healthy passes, fresh broken fails), **not caught** (fresh healthy passes, fresh broken also passes â€” the first failure was leaked worker state, so drop that false catch without marking the test flaky), or **flaky** (fresh healthy fails â€” drop the catch and mark a judged test `unknown`, or skip the witness). When no existing test catches a break, confirm every catching judged test and drop any `not caught` or `flaky` catchers before deciding whether a test earned `keep` or `replaces`.
   - Once a judged test is confirmed `keep`, stop searching for it (while continuing to run it as a surviving test for remaining judged tests).
10. **Report.** Print verdicts, any skipped unimportable base-test-file notices, any `raison.toml` config diff notices, any `conftest.py` / `[tool.pytest...]` edit notices, and full summary counts.

## Detecting a new test (Decided behavior, Proposed mechanics)

Lite judges only tests a PR adds, leaving edits to existing tests for `audit`. raison compares test identity and structure rather than text:

- **Existing test (not judged):** any test on `head` whose `(file path, enclosing Test* class chain, function name)` already existed on `base`, OR whose normalized AST matches a test that disappeared on `base` (renamed or moved without changes), OR whose `(enclosing Test* class chain, function name)` disappeared from another file on `base` (moved and adjusted during a refactor).
- **New test (judged):** any test function on `head` that does not match an existing test above.
- **New parametrize cases (judged):** for an existing test whose `parametrize` decorator changed, compare cases by their parameter values rather than node IDs (since positional IDs like `test[0]` shift on insertion) and judge only cases whose parameter values are new.
- **Ignored in AST matching:** spacing, line breaks, comments, docstrings, quote style, trailing commas, and extra parentheses.
- **Not detected in the first version:** a change in a fixture, module-level constant, or helper outside the test function that alters what a test does without touching the test function's AST â€” including adding cases to `@pytest.fixture(params=...)` in `conftest.py` or appending to a module-level `CASES` list passed to `@pytest.mark.parametrize("x", CASES)`. (Edits to `conftest.py` or pytest config in `pyproject.toml` are surfaced as a notice in the report.)
- **Mechanics (Proposed):** the target language crate (`crates/raison-lang-python/`) parses each test file with `tree-sitter` to extract normalized test-function ASTs (dropping the ignored tokens above) and compare them between `base` and `head` without spawning Python. For existing tests whose `parametrize` decorator changed, the thin runtime plugin supplies collected parameter values (`callspec.params`) so `raison-core` compares parameter values rather than positional node IDs.

## Breaks (Decided behavior, Proposed operator list)

Starting set:

- swap a comparison: `>` to `>=`, `==` to `!=`, `in` to `not in`
- swap `and` and `or`, drop one operand of `and` / `or` (`A and B` to `A` or `B`), or remove `not`
- force a condition to true or false
- change a constant: flip a boolean, add one to an integer, alter a string
- return `None` or `not <expr>` instead of a value (so `assert not fn()` catches falsy returns as well as truthy ones)
- assign `None` instead of the assigned value
- remove a statement by replacing it with `pass` (so single-statement bodies still compile): a call, augmented assignment (`x += 1`), `raise`, `continue`, or `break`

Rules:

- Breaks go only inside functions and methods in the first version. Module-level code is left out because breaks are switched without reloading modules, which only works inside functions.
- Skip docstrings, pieces of f-strings, and string literals inside `raise`, logging, or warning calls so asserting exact wording alone cannot justify a test (catching the `raise` itself still counts).
- Validate each generated break with Python's `compile()` and skip any change that doesn't compile.
- **Any failure counts as catching the break** â€” assertion failure, raised exception (such as `FileNotFoundError` or `KeyError`), or running past the per-test timeout.
- Some breaks don't change behavior, so no test can catch them. They cost time but never justify a test.

### Switching breaks (Proposed)

raison writes each `source` file once with every break built in inline at its site (`broken if _rz(id) else healthy` for expressions, `if not _rz(id): <stmt>` for removable statements). The worker sets the active break ID in memory before each run (for judged tests, only during `pytest_runtest_call`, keeping `setup` healthy), and subprocesses read it from an environment variable (`RAISON_BREAK`). Before every test in both the trace run and the worker, the plugin clears any `cache_clear()` caches (such as `functools.lru_cache`) on modules under `source` so cached results neither hide break sites during tracing nor leak across breaks. The same `_rz(id)` helper records which break sites each test reaches during the trace run, so tracing and break switching use one mechanism. The pilot exercised this across 2,300 to 2,840 breaks per PR on rulepack with zero compile errors and zero rewrite-induced test failures.

This replaces purging modules from `sys.modules` between breaks. Purging leaves `from x import y` references, pytest's collected items and caches in other modules running the healthy code, which hides breaks and causes wrong flags. It also costs a reload per break. Purging modules (together with test modules, then collecting tests again) is the fallback only if Step 3 shows inline switching cannot work on a class of Python code.

## Traceability (Decided behavior, Proposed mechanics)

- **Phase-split tracing (Decided).** During the trace run, each inline `_rz(id)` call records `(break_id, phase, test_id)` where `phase` is `call` during `pytest_runtest_call` and `setup` during fixture setup/teardown. Judged tests use `call`-phase reaches only (so fixture setup like `packs lock` neither attributes unrelated breaks nor grants a bogus `keep`); existing and deleted base witnesses use all-phase reaches so an existing test that asserts inside its fixture still counts as a witness.
- **Cache clearing.** Clear `cache_clear()` caches under `source` before every test in both the trace run and the worker, so a second test calling an `@lru_cache` function still records its break sites during trace.
- **Subprocesses count.** Many tests start the program as a separate process (88 of rulepack's 434 tests). The trace follows subprocesses, passing the test's id and phase in environment variables so their break sites are recorded for the right test and phase. Breaks reach subprocesses through `RAISON_BREAK`.
- **Module-level code** gets no breaks in the first version, so it is not traced for breaks. A test that only reads module constants or tests module-level imports has no relevant breaks and is `not-judged`.
- **Source reads (no special verdict).** Under inline switching, source files are written once before tracing and never change between breaks, so opening a source file does not catch breaks. Treating source reads as `unknown` would also let an agent silence a `duplicate` flag with `open(mod.__file__).close()` and hide legitimate tests that read data files under `source`.
- **Determinism.** raison always sets `PYTHONHASHSEED=0`. Framework-specific seeds (such as Hypothesis or `pytest-randomly`) are configured in `test-command`.
- **Parallel runs** record each worker's tests separately.
- **Old code that only tests still use** looks healthy in a trace. Finding it needs a separate check for callers outside the tests, planned with upkeep.

## Command line (Proposed)

```text
raison trace                                    show which tests run which code
raison check --base origin/main                 lite: judge working tree vs merge-base
raison check --base origin/main --base-config   lite: enforce base-branch raison.toml (CI)
raison audit                                    full: judge the whole suite (later)
```

`check` and `audit` accept `--time-limit`, which overrides `time-limit` in `raison.toml`.

| Exit code | Meaning |
|---|---|
| `0` | raison ran, whether or not it flagged anything |
| `1` | reserved for future block mode |
| `2` | raison could not run: bad config, failed self-check, or broken environment |

Example report:

```text
notice      PR modifies tests/conftest.py

keep        tests/test_booking.py::test_zero_nights
            only test that catches booking.py:12  nights > 0  ->  nights >= 0

replaces    tests/test_booking.py::test_refund_v2
            replaces deleted test_refund_old (booking.py:29)

duplicate   tests/test_booking.py::test_zero_nights_again
            all 9 caught breaks are also caught by:
              test_refund (tests/test_booking.py:40, 12ms)  7 breaks
              test_cli_book (tests/test_cli.py:22, 380ms)   2 breaks

keep-one    test_late_fee, test_late_fee_applies
            both catch the same breaks and no existing test does; keep one

keep-some   test_parse_a, test_parse_b, test_parse_c
            no test has a unique break; keep test_parse_b, or test_parse_a and test_parse_c

no-reason-yet  tests/test_cli.py::test_export_csv
               tried 100 of 240 breaks; 14 caught breaks all shared with test_cli_full (tests/test_cli.py:11, 420ms)

8 results: 1 keep, 1 replaces, 5 flagged, 1 no-reason-yet, 0 not-judged, 0 unknown
```

## Configuration (Decided mechanics, Proposed schema)

`raison.toml` at the repository root:

```toml
source = ["src"]
tests = ["tests"]
test-command = ["python", "-m", "pytest", "-m", "not slow"]
time-limit = "5m"        # budget for the break search; --time-limit overrides it
```

- **Base-branch enforcement in CI:** CI passes an explicit `--base-config` flag (rather than sniffing `CI=true`) so `raison.toml` is read from `base` and any proposed config change is printed in the report.
- **First-PR onboarding:** When `--base-config` is set and `raison.toml` does not exist on `base` yet, print a prominent notice and use the PR's config instead of exiting 2.
- **Test-harness edits:** Print a one-line notice in the report whenever the PR edits `conftest.py` or `[tool.pytest...]` in `pyproject.toml`.

## Where it runs (Decided)

- **CI (first).** Lite runs on each PR with a `time-limit` search budget (5 minutes by default; CI sets its own job timeout covering setup, trace, and search) and stays warn-only until real PR replays prove `>=85%` actionable flag precision.
- **Pre-push (second).** Lite as a pre-push hook, with a time budget set from Step 4's measured times. A pre-commit hook would need a cached trace, which conflicts with storing nothing between runs.
- **Full (last).** Runs on a schedule and only suggests. Before suggesting a deletion, it removes the test in a scratch copy and confirms that the remaining tests still catch every break. When two tests catch the same breaks, `audit` prefers keeping the faster one.

raison runs the project's tests, so it runs the PR's code. In CI it needs no secrets and no write access.

## Stored reasons (later, with upkeep)

A small file in the repository, written by raison and reviewed like a lockfile:

```toml
[tests."tests/test_booking.py::test_zero_nights"]
function = "booking.can_book"
code = "nights > 0"
break = "nights >= 0"
```

It lets raison say when and why a test lost its purpose, and later lets lite warn when a PR deletes the only test protecting a stored reason. It points to code, not line numbers. CI reruns any new or changed entry instead of trusting it.

## Shape (Decided)

Start fresh, with no dependency on BeTell, test-reducer, or prune-tests, and no copied code. Rust is preferred and Python is the fallback. Organize the repository as a Cargo workspace with compile-time isolation between the language-agnostic core, per-language crates, and thin runtime plugins (see [ARCHITECTURE.md](../ARCHITECTURE.md) for the crate layout, interfaces, and seams):

- **Language-agnostic core (`crates/raison-core/`):** `raison.toml` config, git diffs, generic scratch copies, break scheduling, witness selection, verdict logic, reporting, and the seams connecting to languages (`Language` for static syntax and rewriting; `TestRunner` / `WorkerSession` for dynamic execution). `raison-core` has zero `tree-sitter-*` or language-crate dependencies, enforced at compile time and by `crates/raison-langs/tests/architecture_guard.rs`.
- **Target-language crate (`crates/raison-lang-python/`):** owns everything Python in one crate â€” static `tree-sitter-python` source/test discovery, normalized test-function AST extraction, break generation, inline-switch rewriting, test-harness edit notices (`conftest.py`, `[tool.pytest...]`), scratch `.venv` `.pth`/shim prep, and the `PythonAdapter` runner wiring.
- **Thin target-language runtime plugin (`crates/raison-lang-python/runtime/raison/`):** lives inside its language crate (keeping target-language manifests and lockfiles out of the repo root) and handles strictly dynamic execution inside the target interpreter and test runner â€” validating rewritten files with `compile()`, collecting dynamic parametrized test cases (`callspec.params`), running phase-split traces (`call` vs `setup`/`teardown`, subprocess propagation, cache clearing), and keeping a persistent worker warm to run chosen tests with the requested break switched on.
- **Language catalog & CLI (`crates/raison-langs/`, `crates/raison-cli/`):** `raison-langs` registers feature-gated language crates (`lang-python`, and future `lang-<other>` crates); `raison-cli` is a thin binary wiring CLI arguments and exit codes to `raison-core` and `raison-langs`.

**Rust as a target language** is later work: each break needs a recompile, and mapping tests to lines is less direct. [cargo-mutants](https://github.com/sourcefrog/cargo-mutants) already makes breaks in Rust code and should be studied first, as [mutmut](https://github.com/boxed/mutmut) should be for switching breaks in Python.

## Speed (Decided target, Proposed mechanics)

The trial took about 5.8 seconds per break with five workers. The 13 deletable tests reached a median of 517 breaks each (from 74 to 1,463), and the 30 useful ones a median of 314 (from 1 to 1,513). At the trial's pace, a typical useless test needs about 50 minutes.

**Target:** keep **engine overhead** (dispatch, switching, cache clear, IPC â€” excluding the project's own test and witness runtime) negligible, and reach **at most 0.5 seconds per break on 5 workers on the Step 3 benchmark** (the 11 deletable + 30 useful rulepack tests). In pilot Run 4 on 2 CPUs, PRs whose judged tests were all in-process ran at `0.99 s/break` (`d950c11`), `1.03 s/break` (`5660580`), and `6.54 s/break` (`4c519ac`) â€” roughly `0.36`, `0.38`, and `2.6 s/break` scaled to 5 workers â€” with the time dominated by witness test runtime rather than engine overhead. Step 3 checks the target on the fixed benchmark, and Step 4 measures wall time on real PRs.

**Budget and slow cases:** `time-limit` (5 minutes by default) covers the **break search only** â€” preparing copies, the self-check, and tracing run outside that budget (in the pilot on 2 CPUs, tracing took 42 to 138 s; CI sets a separate job timeout for the whole run). Two cases dominate wall time regardless of engine speed:

- **Slow subprocess duplicates:** a `0.6â€“1.25 s` subprocess duplicate has a hard floor set by its own process startup (`6bc104b` took `0.89â€“1.60 s/break` across 188â€“514 breaks).
- **Proving a unique break on a hot function:** even a 2 ms unit test (`4c519ac`, `d950c11`) takes ~100â€“140 worker-seconds to prove unique if its break sits on a function reached by 150+ existing tests (including slow subprocess tests), because every reacher must pass.

When a PR hits either case past `time-limit`, remaining unresolved tests end cleanly as `no-reason-yet` with partial shared-catch evidence (verified in pilot run 4: `3bada97` and `6bc104b` stopped search at 303.7 s and 301.2 s; total wall time including setup and trace was 487 s and 444 s).

Because every verdict after `keep` requires trying every relevant break, the cost of each break run is the main bottleneck. Lite addresses this in four ways:

1. **Inline break switching without reloading** (see [Switching breaks](#switching-breaks-proposed)), instead of paying Python + pytest startup or a module reload per break.
2. **Phase-split tracing** so fixture setup breaks are not attributed to judged tests while still letting setup assertions act as witnesses.
3. **Tier-first, breadth-first, runtime-weighted break ordering** (lowest total reaching-test runtime first within each tier) so useful tests hit cheap-to-prove unique breaks early, plus **witness reuse** so duplicate tests confirm shared catches against already-chosen witnesses first, and **parallel witness verification** across idle workers when confirming a unique break on a hot function.
4. **Search `time-limit` checked between witness batches** and **partial-catch evidence on `no-reason-yet`** so slow subprocess duplicates or hot-function checks bound search time cleanly.

## Evidence so far

The trial ran 1,136 of 2,432 breaks on rulepack at `51904227`, against [issue #679](https://github.com/justmatias/rulepack/issues/679). The issue proposes 14 deletions: 11 without conditions and 3 with one. One of the 11 is skipped on Windows because its fixture needs symlinks.

| Group | Unique break found | Flagged | Unfinished |
|---|---|---|---|
| 30 useful tests | 8 | 1 | 21 |
| 13 deletable tests | 0 | 0 | 13 |

- An earlier partial run finished 4 of the 13 and flagged all 4.
- The flagged useful test did catch its only break, but 7 other judged tests caught it too. Why the break kinds missed what it protects is not yet known.
- 9 of the unfinished useful tests shared catches with deletable tests only, and the remaining tests were never run on those breaks.
- The false-alarm rate is still unmeasured.

## Build order (Decided)

Nothing here starts without the owner's go-ahead. Each step has to pass its check before the next one starts.

| Step | Delivers | Done when |
|---|---|---|
| 0. Trial | First evidence | Done, partial (see above) |
| 1. False alarms | A sample of newly added test cases from past rulepack PRs (starting with 60â€“100 test cases, sized to yield enough flags â€” see below), pre-labeled blindly by the owner per [`criteria.md`](https://github.com/justmatias/raison/blob/test/pilot-prototype/experiments/pilot/criteria.md), judged in CI with a generous search cap safely below the 180 m job timeout (e.g. `9000 s` so result JSON and per-break `break_events` always save cleanly to derive 300 s recall from the same run) | Measures `u`, wrong-flag rate `f`, strict false-alarm rate, recall `s` (uncapped and at 300 s), **actionable precision** (`right / all flag items`, where `unwanted` counts against precision) and **bug-protection precision** (`(right + unwanted) / all flag items`). Meets the numeric pass/fail/borderline rule below. Done before any Rust code |
| 2. Trace & isolation | `raison trace` for Python, per-worker scratch copies, read-only `.venv` `.pth`/shim override, and the up-front self-check | Matches phase-split break-site reachability (`call` vs `setup`/`teardown`) on rulepack including subprocesses and cache clearing; proves per-worker scratch isolation and catches an injected break in both in-process and CLI subprocess self-checks |
| 3. Breaks | A verdict for one named test, with breaks switched inline | Run on Linux, so all 11 unconditional deletions can run. Flags at least 9 of those 11, judged without the deletable tests present, and wrongly flags at most 1 of the 30 useful ones. At most 0.5 s per break on 5 workers on that fixed benchmark (with engine overhead reported separately from test runtime). Tests plain module-level dict caches (comparing fresh-process trace vs suite trace if needed). Before starting, explain why the trial wrongly flagged one useful test. **Stop and rethink if it fails** |
| 4. CI gate | `raison check` | Replayed on past rulepack PRs, measuring wall time, time per break, false-alarm rate, and flag precision |
| 5. Pre-push | Lite as a pre-push hook | Stays within the budget set from Step 4's times |
| 6. Upkeep | `raison audit`, stored reasons | Finds tests that lost their purpose in rulepack's history, preferring faster tests on overlaps |

### Setting the false-alarm limit (Decided)

Actionable flag precision depends on how many of the judged tests are really useless. With `u` the share of new test cases that are useless, `s` the share of those useless test cases that raison catches in a flag, and `f` the **wrong-flag rate on useful test cases** (`(false_alarm + unwanted) / useful`, matching the 85% actionable precision gate; the strict `false_alarm / useful` rate is reported beside it):

```text
precision = sÂ·u / (sÂ·u + fÂ·(1 âˆ’ u))
```

Reaching 85% actionable precision needs `f â‰¤ 0.15Â·sÂ·u / (0.85Â·(1 âˆ’ u))`. With `s = 0.8`:

| Useless share `u` | Highest `f` for 85% actionable precision |
|---|---|
| 3% (rulepack's existing suite) | about 0.4% |
| 30% | about 6% |

**Units:** sample size, `u`, `s`, and `f` are counted **per test case** (known before seeing any verdicts; a useless test case counts as caught by `s` if it is flagged standalone or belongs to a `keep-one` / `keep-some` group where dropping it still leaves a valid keep set). **Flag precision** is counted per **flag item** (1 per standalone flag, 1 per `keep-one` / `keep-some` group). The owner pre-labels every sampled new test case as `useful` or `useless` *before* seeing verdicts, and labels every flag item as `right`, `right for the verdict, unwanted`, or `false alarm` (see [`criteria.md`](https://github.com/justmatias/raison/blob/test/pilot-prototype/experiments/pilot/criteria.md)).

Showing `>= 85%` actionable precision with an **exact one-sided 95% lower bound** depends on the **number of flag items**, not just total test cases:

| Wrong flag items (`false alarm` + `unwanted`) | Total flag items needed for exact one-sided 95% lower bound `>= 85%` |
|---|---|
| 0 | 19 |
| 1 | 30 |
| 2 | 40 |

Step 1 starts with **60â€“100 newly added test cases** run in CI with a generous search cap (`--time-limit 9000` under a 180 m job timeout, logging each break's completion timestamp and catch data so the 300 s search cap is simulated on identical data):

- **Pass:** at least 15 flag items observed and actionable precision `>= 85%` (with exact one-sided 95% lower bound `>= 70%`), and 300 s recall `s` is useful enough to justify CI cost.
- **Fail:** actionable precision's exact one-sided 95% upper bound falls below `85%` (for example, `>= 6` wrong out of 15, upper bound 80.9%; or `>= 8` wrong out of 25, upper bound 83.0%) â€” stop and rethink Lite or pivot to `audit`.
- **Borderline:** everything between Pass and Fail (including too few flag items `< 15` to judge precision) â€” decide whether to expand the sample to hit the flag-item table above or revisit the 85% precision goal.

## Pilot

Five CI runs before Step 1, covering 10 real rulepack PRs, to stress-test the spec and fix gaps before scaling up. Its code is in [`experiments/pilot/`](https://github.com/justmatias/raison/tree/test/pilot-prototype/experiments/pilot) and is throwaway; full results and raw JSONs for all five runs are in [`results.md`](https://github.com/justmatias/raison/blob/test/pilot-prototype/experiments/pilot/results.md).

- **Run 1 (4 PRs, 10 tests, draft 5 â€” owner-labeled):** 5 flagged (`duplicate`: 2 `right`, 1 `unwanted`, 2 `false alarm`), 4 `keep` (all wanted), 1 `not-judged`. On the 7 newly added tests in Run 1: 2/2 flags were `right` with 0 false alarms. All 3 bad/unwanted flags came from lightly-edited existing tests in one refactor PR (`98ebc5f`). Exposed fixture-setup tracing, 21â€“51 test covering lists, `keep (crash only)` mislabeling `FileNotFoundError`, and the `Twins` definition bug.
- **Run 2 (4 PRs, draft 6):** confirmed draft 6 fixes â€” `98ebc5f` exited cleanly in 0.1 s (0 flags), `6bc104b` covering lists shrank from 21 & 44 tests to 4 tests each with 41% faster search, and `d43d36f` got a clean `keep`. Exposed `order_breaks` sorting `rank` before the PR-changed tier.
- **Run 3 (8 PRs, 6 new PRs â€” flags not yet owner-labeled):** exercised `keep-one`, `catches-nothing`, unimportable base-file notices, multi-case fixture parametrization, lazy-import perf tests, and zero-source-diff crash-recovery PRs. Exposed three bugs (`return None` missing `assert not fn()`, `BoolOp` never dropping an operand, and serial witness stalls on hot functions + missing `time-limit` check inside witness search) plus real-world blind spots (at least 4 unlabelled flags in `23aa412` and `8fd1913` hit crash-recovery and lazy-import blind spots).
- **Run 4 (5 PRs, `--time-limit 300` â€” flags not yet owner-labeled):** confirmed `BoolOp` operand-dropping rescued three `keep` verdicts (`5660580`, `d950c11`) and `return not <expr>` turned a false `catches-nothing` into a 1-witness `duplicate`; hard 300 s search cap stopped `3bada97` (previously 52+ min uncapped) and `6bc104b` cleanly at 303.7 s and 301.2 s with actionable `no-reason-yet` output (both Run 1 `right` duplicates in `6bc104b` became `no-reason-yet` under 300 s).
- **Run 5 (5 PRs, draft 8 engine, `--time-limit 9000` â€” flags not yet owner-labeled):** validated phase-split tracing, call-only judged catches, trace/worker cache clearing, three-way confirmation, runtime-weighted break ordering, and `break_events` replay on all 5 PRs (including `3bada97`, which finished cleanly at 7,922 s under the 9,000 s cap). Exact `replay_verdicts` matched 20/20 uncapped verdicts and 20/20 Run 4 300 s verdicts; all 9/9 `keep` verdicts finished within 224 s and all 5/5 `no-reason-yet` cases at 300 s resolved to `duplicate` when run to completion.
- **Not tested by the pilot:** per-worker scratch copies (pilot shared one clone), the up-front self-check, read-only `.venv` shim override, working-tree diffs, and real-PR `replaces`/`keep-some` verdicts (the verdict edge cases are checked in `selftest.py`).
- **Still for Step 1:** measuring `u`, `f`, `s` (uncapped and at 300 s), and actionable flag precision on a fresh, blindly pre-labeled sample.

## Known risks

| Risk | Plan |
|---|---|
| **Most flags could be wrong.** Only about 3% of rulepack's existing tests were judged deletable. If new tests are as rarely useless, even a 1% false-alarm rate makes nearly 30% of flags wrong | Step 1 measures the useless share among new tests and sets the false-alarm limit from the 85% precision goal; Step 3 allows at most 1 wrong flag in 30; Step 4 measures flag precision; stay warn-only until `>=85%` precision is proven |
| Unit vs. integration test overlap (e.g. a focused unit test duplicating a broad CLI test) | Show each covering test's file path and runtime; hint when the new test is at least 5Ã— faster; prefer faster tests in `audit` |
| Some useful tests cannot be justified by single-site breaks: negative/"stays silent" tests with no explicit branch, structural "do it once" / lazy-import / deduplication invariants (no `if` branch to flip), fault-injection / write-ordering crash-recovery tests, or CLI guard tokens like `"--"` | Show evidence; the agent explains in the PR; add targeted break kinds only if Step 1 shows new tests hit a pattern often |
| A test runs the code under test inside a fixture and only asserts on the result in its body | If the body reaches no `source` breaks, it is `not-judged`. If the body catches 0 breaks while fixture setup/teardown reached other breaks, it is also `not-judged` (logic ran in setup) rather than falsely flagged `catches-nothing`. Known limits of this conservative rule: an autouse fixture that touches `source` can suppress `catches-nothing` on tests using it, and a fixture-driven test whose body catches one shared break can still be flagged `duplicate`; Step 1 counts this `not-judged` reason separately so its effect on recall `s` is visible |
| A test that protects only module-level code (a constant or decorator) cannot earn `keep` in the first version | Such tests are `not-judged`, not flagged; add module-level breaks if Step 1 shows such tests matter |
| Too slow for CI / slow subprocess duplicates hit `no-reason-yet` | Inline break switching without reloading; phase-split tracing; PR-diff-first and breadth-first ordering; witness reuse; search-only `time-limit`; per-test timeout; `<=0.5 s` per break required on the Step 3 benchmark; actionable partial evidence on `no-reason-yet` |
| Inline break switching fails for some code, or the worker leaks state between runs (including plain module-level dict caches without `cache_clear()`, where healthy cached state can hide break sites during trace or mask breaks during search) | Self-check before judging; clear `cache_clear()` caches before every test in trace and worker; confirm with broken â†’ healthy (three outcomes: caught, not caught, flaky) restarting on fresh workers if healthy fails; check plain dict caches in Step 3 (optionally comparing a fresh-process trace of each judged test against the suite trace and restarting workers when they differ; existing witnesses hidden by plain caches remain a documented limit); purge/reload only as a fallback in Step 3 |
| The kinds of breaks miss what a test protects | Explain the trial's wrong flag before Step 3; add kinds only when a real case needs one |
| Flaky judged or existing tests | Confirm both judged tests (before `keep`) and existing/base witnesses (before `duplicate` / `replaces`) with broken â†’ healthy, restarting once on worker-state leak; report flaky judged tests as `unknown` |
| Tests load installed code, not the scratch copy | Self-check before judging (tested in Step 2); share `.venv` read-only with `PYTHONPATH` and console-script shim override |
| Python reuses stale compiled files | `PYTHONDONTWRITEBYTECODE=1` in scratch copies |
| Tests share a port, database, or external folder | Allow one worker; document the limit |
| Agent tries to game the gate (skipping tests, editing `conftest.py`/`pyproject.toml`) | Skipped tests show as `unknown`; `conftest.py`/`pyproject.toml` edits trigger a report notice; error/log string mutations excluded; parametrized cases judged per case; no source-read opt-out |

## Open questions

1. **Precision goal:** what to do if Step 1's 60â€“100 test sample comes back borderline for the 85% precision target (see [Setting the false-alarm limit](#setting-the-false-alarm-limit-decided)).
2. **Blocking rollout:** whether to enable block mode (exit `1`) after Step 4 proves `>=85%` flag precision, or keep warn-only permanently.
