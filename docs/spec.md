# raison spec

**Status:** draft 4, 2026-12-25. Spec only: no experiment or implementation until the project owner asks. The rulepack trial was stopped early and neither proved nor disproved the idea.

Sections marked **Decided** were settled by the project owner. **Proposed** is a suggestion not yet settled. **Open** needs an answer. What raison does and why is Decided. How it does it stays Proposed until the build step that tests it passes.

## Problem

Coding agents add tests far more often than they remove them. In rulepack, between 2026-11-29 and 2026-12-24, 128 of the 198 commits that added or removed test functions only added them, and 10 only removed them. The suite gets slower and harder to maintain, and nobody can say which tests matter.

## What raison does (Decided)

raison asks every test for its reason to exist: a small bug that this test catches and no other test does.

It has two modes:

| Mode | Command | Question | Judges | Runs | Result |
|---|---|---|---|---|---|
| **Lite** (the gate) | `raison check` | Does this new test deserve to be added? | Tests a PR adds or changes | On each PR: CI first, then pre-push | Warns |
| **Full** (upkeep) | `raison audit` | Does this old test still deserve to stay? | The whole suite | On a schedule | Suggests deletions |

Lite judges only the PR's tests, but it still runs other tests: the whole suite once to build the trace, then the tests that share code with each break.

It uses two techniques together:

- **Traceability** records which code each test runs. It finds suspects.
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
| **Trace** | The map from each code line to the tests that run it |
| **Break** | One small change to the code, such as `>` to `>=` |
| **Relevant break** | A break on a line inside a function or method that the test runs. Module-level lines have no relevant breaks in the first version |
| **Caught** | A test passes on the healthy code and fails with the break |
| **Unique break** | A break that only one test catches |
| **Reason** | The unique break that justifies a test |
| **Twins** | New tests that catch exactly the same breaks, where no existing, `keep` or deleted base-branch test catches any of those breaks |

## Verdicts (Decided)

A verdict covers one test case (pytest node ID). In the report, cases of one test function are rolled up under the function when they all share a verdict.

| Verdict | Meaning | Flagged? |
|---|---|---|
| `keep` | Has a unique break, which is shown. Reads `keep (crash only)` when every unique break it has was caught only by crashing | No |
| `replaces` | No unique break. Every break it catches is also caught by an existing test, a new `keep` test, or a deleted base-branch test, and at least one only by deleted base-branch tests | No |
| `duplicate` | Every break it catches is also caught by an existing test or a new `keep` test. Lists the tests that cover them | Yes |
| `keep-one` | Twins, or several new tests that replace the same deleted test(s). Keep one of them | Yes, as one group |
| `keep-some` | New tests that overlap without being twins, where no test has a unique break. Shows the smallest sets to keep, such as "keep `B`, or keep `A` and `C`" | Yes, as one group |
| `catches-nothing` | Has relevant breaks but catches none of them | Yes |
| `no-reason-yet` | Time ran out before a unique break was found. Shows `"tried N of M breaks"` plus any shared-catch evidence so far | Warning, not a flag |
| `not-judged` | Has no relevant breaks, such as a check on YAML rules or packaging, or a test that only reads module constants | No |
| `unknown` | Flaky, failing on healthy code, skipped, or reads source files (`unknown (reads source)`) | No |

### Deciding a verdict (Decided)

raison decides each judged test's verdict in this order and stops at the first match:

1. **`unknown`** if the test is flaky, fails or is skipped on healthy code, or opens files under `source`.
2. **`not-judged`** if it has no relevant breaks.
3. **`keep`** if it has a confirmed unique break.
4. **`no-reason-yet`** if time ran out before every relevant break was tried. Every verdict below needs all of them tried.
5. **`catches-nothing`** if it caught no break.
6. **`duplicate`** if an existing test or a new `keep` test also catches every break it catches.
7. **`replaces`** if every break it catches is also caught by an existing test, a new `keep` test, or a deleted base-branch test. When several new tests replace the same deleted test(s), they are flagged together as `keep-one (replaces <old test>)` instead.
8. **`keep-one`** or **`keep-some`** for the rest. Each of these tests catches at least one break that only other new, not-`keep` tests also catch. Twins are reported as `keep-one`. Other overlapping tests are reported as `keep-some`, with the smallest sets of tests that still catch all of those breaks.

### Twins, overlaps and duplicates (Decided)

- Once a new test earns `keep`, it counts as an existing test for the remaining judged tests. A second new test whose caught breaks are all also caught by that `keep` test is flagged `duplicate` of it, not `keep-one`.
- For `keep-one`, the agent, which knows why it wrote the tests, picks which to keep. The next run confirms the remaining test has its own reason.
- A new test that duplicates an existing test is flagged `duplicate`, and the existing one stays. When the new test is at least 5× faster than every test covering it, the report adds a hint that swapping is a question for `audit`.
- A `duplicate` verdict is evidence, not proof. Two tests can catch the same breaks and still protect different behavior (such as a fast unit test overlapping a broad CLI test), so the report shows each covering test's file path and runtime.

### Tests the PR deletes or edits (Decided)

When judging new tests, tests that the PR deletes or edits still count, in their base-branch version. Without this, deleting an old test makes its replacement look unique.

- A base-branch test that fails on healthy PR code is ignored, because the behavior it checked has changed.
- An edited test is never compared with its own base version.
- **Execution (Proposed):** run the deleted and edited tests from the base-branch versions of their files against the PR's `source`.

## How lite works (Proposed)

1. **Find the tests to judge.** Compare `merge-base(<base>, HEAD)` with the current working tree. A test counts only if its code or parametrized cases really changed, ignoring renames, moves and formatting (see [Detecting a changed test](#detecting-a-changed-test-decided-behavior-proposed-mechanics)). If none did, stop with success.
2. **Prepare scratch copies.** Copy tracked and working-tree repo files (excluding `.git`, `.venv`, and caches) to scratch folders, one per worker. Share the existing `.venv` read-only via `PYTHONPATH` (plus a scratch `.pth`/shim override for console scripts) and set `PYTHONDONTWRITEBYTECODE=1`.
3. **Write the breaks.** Write each `source` file in the scratch copies once, with every break built in and switched off (see [Switching breaks](#switching-breaks-proposed)).
4. **Self-check.** Switch on an obvious break and confirm that tests fail in the worker. When subprocess tests are observed or configured, also confirm a CLI subprocess fails on the break. If any check still passes, tests are loading code from elsewhere; stop with exit code 2.
5. **Trace.** Run the suite on healthy code with `PYTHONHASHSEED=0` and record the lines each test runs, the files it opens under `source`, and its healthy duration. Run the PR's deleted and edited base-branch tests against healthy PR `source` to find which still count. Tests that fail or are skipped become `unknown`.
6. **Sort.** Mark tests that open files under `source` as `unknown (reads source)`, and tests with no relevant breaks as `not-judged`.
7. **Try breaks** for each remaining test, cheapest and highest-signal first, going breadth-first across lines and functions (one break per line before a second break on the same line):
   1. lines modified or added by the PR
   2. lines that only this test runs
   3. shared lines, those with the fewest tests first
8. **For each break,** switch it on and run the judged tests that reach it (including already-`keep` new tests) in the scratch folder's worker. Enforce a per-test timeout of `max(5s, 5 × healthy_duration)`. If a judged test catches the break, run the existing tests (and the base-branch deleted or edited tests that still count) that reach it, and stop at the first that also catches it.
9. **Confirm.**
   - Before marking a judged test `keep`, rerun it on healthy code and with the break to rule out flakiness, then stop searching for that test (while continuing to run it as an existing test for remaining judged tests).
   - Before letting an existing test trigger a `duplicate` verdict, confirm that existing test once on healthy and broken code; skip flaky existing tests as `unknown`.
10. **Report.** Print verdicts, any `raison.toml` config diff notices, any `conftest.py` / `[tool.pytest...]` edit notices, and full summary counts.

## Detecting a changed test (Decided behavior, Proposed mechanics)

raison compares test structure rather than text:

- **Function diff:** compare each test function on base and PR without its function name and docstring, but with the enclosing `class Test*:` identity, so moving a method to a different test class counts as a change.
- **Ignored:** spacing, line breaks, comments, quote style, trailing commas, and extra parentheses.
- **Counts as a change:** anything else in the body, arguments, enclosing class, or decorators (including `parametrize`, assertion values, and renamed local variables).
- **Renamed or moved test:** a test that disappears on one side and appears on the other with the same structure and class context is the same test, so it is not judged.
- **Parametrized cases:** compare cases by their parameter values, not by node ID, because positional ids like `test[0]` shift when a case is inserted. If the function body or non-parametrize decorators changed, judge all its cases; if only `parametrize` changed, judge only cases whose values are new.
- **Not detected in the first version:** a change in a fixture or helper outside the test function that alters what a test does without touching the test. (Edits to `conftest.py` or pytest config in `pyproject.toml` are surfaced as a notice in the report.)
- **Mechanics (Proposed):** the Python adapter parses each test file with Python's `ast` module, which already drops everything in the ignored list, and outputs one normalized dump per test and per parametrized case. Rust compares the dumps.

## Breaks (Decided behavior, Proposed operator list)

Starting set:

- swap a comparison: `>` to `>=`, `==` to `!=`, `in` to `not in`
- swap `and` and `or`, or remove `not`
- force a condition to true or false
- change a constant: flip a boolean, add one to an integer, alter a string
- return nothing instead of a value
- assign `None` instead of the assigned value
- remove a statement by replacing it with `pass` (so single-statement bodies still compile): a call, `raise`, `continue`, or `break`

Rules:

- Breaks go only inside functions and methods in the first version. Module-level code is left out because breaks are switched without reloading modules, which only works inside functions.
- Skip docstrings, pieces of f-strings, and string literals inside `raise`, logging, or warning calls so asserting exact wording alone cannot justify a test (catching the `raise` itself still counts).
- Validate each generated break with Python's `compile()` and skip any change that doesn't compile.
- **A crash counts as catching the break,** and the report says `"caught by crash"`. A test whose unique breaks were all caught only by crashing is `keep (crash only)`. Whether such tests should be flagged waits for Step 1 data.
- A test that runs past its per-test timeout counts as catching the break.
- Some breaks don't change behavior, so no test can catch them. They cost time but never justify a test.

### Switching breaks (Proposed)

raison writes each `source` file once with every break built in. Each function checks which break is active and runs the matching version, or the healthy one. The worker sets the active break before each run, and subprocesses read it from an environment variable (such as `RAISON_BREAK`). mutmut 3 works this way and calls the dispatch a "trampoline".

This replaces purging modules from `sys.modules` between breaks. Purging leaves `from x import y` references, pytest's collected items and caches in other modules running the healthy code, which hides breaks and causes wrong flags. It also costs a reload per break. Purging modules (together with test modules, then collecting tests again) is the fallback only if Step 3 shows switching cannot work.

## Traceability (Decided behavior, Proposed mechanics)

- **Subprocesses count.** Many tests start the program as a separate process (88 of rulepack's 434 tests). The trace follows subprocesses, passing the test's id in an environment variable so their lines are recorded for the right test. Breaks reach subprocesses through the same kind of variable.
- **Module-level code** gets no breaks in the first version, so it is not traced for breaks. A test that only reads module constants has no relevant breaks and is `not-judged`.
- **Source reads.** An audit hook (`sys.addaudithook`) records the files each test opens under `source`. A test that reads source files, for example with `open` or `inspect.getsource`, would catch every break, so it is `unknown (reads source)`.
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
time-limit = "5m"        # the only time budget; --time-limit overrides it
```

- **Base-branch enforcement in CI:** CI passes an explicit `--base-config` flag (rather than sniffing `CI=true`) so `raison.toml` is read from `base` and any proposed config change is printed in the report.
- **First-PR onboarding:** When `--base-config` is set and `raison.toml` does not exist on `base` yet, print a prominent notice and use the PR's config instead of exiting 2.
- **Test-harness edits:** Print a one-line notice in the report whenever the PR edits `conftest.py` or `[tool.pytest...]` in `pyproject.toml`.

## Where it runs (Decided)

- **CI (first).** Lite runs on each PR within `time-limit` (5 minutes by default) and stays warn-only until real PR replays prove `>=85%` flag precision.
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

Start fresh, with no dependency on BeTell, test-reducer, or prune-tests, and no copied code. Rust is preferred and Python is the fallback.

- **One Rust program (single crate to start):** Git diffs, comparing test dumps, break generation (`tree-sitter-python`) and writing the switchable source files, scratch copies, scheduling, verdict logic, and reports.
- **A small Python adapter (pytest plugin + persistent worker):** outputs normalized `ast` dumps of tests, validates generated break syntax (`compile()`), collects and traces tests (including the source-read audit hook), and runs chosen tests with the requested break switched on.

**Rust as a target language** is later work: each break needs a recompile, and mapping tests to lines is less direct. [cargo-mutants](https://github.com/sourcefrog/cargo-mutants) already makes breaks in Rust code and should be studied first, as [mutmut](https://github.com/boxed/mutmut) should be for switching breaks in Python.

## Speed (Decided target, Proposed mechanics)

The trial took about 5.8 seconds per break with five workers. The 13 deletable tests reached a median of 517 breaks each (from 74 to 1,463), and the 30 useful ones a median of 314 (from 1 to 1,513). At the trial's pace, a typical useless test needs about 50 minutes.

**Target:** at most 0.5 seconds per break with five workers on rulepack, about 12× faster than the trial. That finishes a typical useless test within the 5-minute budget. Tests that reach more breaks end as `no-reason-yet`. Step 3 has to meet the target, and Step 4 checks it on real PRs.

Because every verdict after `keep` requires trying every relevant break, the cost of each break run is the main bottleneck. Lite addresses this in three ways:

1. **Switching breaks without reloading** (see [Switching breaks](#switching-breaks-proposed)), instead of paying Python + pytest startup or a module reload per break.
2. **PR-diff-first and breadth-first break ordering** so useful tests hit a unique break early.
3. **Partial-catch evidence on `no-reason-yet`** so even time-capped runs give actionable output.

A useless test remains the slow case, since every relevant break gets tried.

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
| 1. False alarms | At least 60 tests added by past rulepack PRs, judged with the existing trial prototype against each PR's suite and checked by the owner against criteria written before seeing results. It runs unattended for as long as it takes, about 1–2 days at the trial's pace | Measures the share of new tests that are useless and the false-alarm rate with its 95% upper bound. The upper bound is at or below the limit worked out from that share (see [Setting the false-alarm limit](#setting-the-false-alarm-limit-decided)), adding tests if 60 are not enough. Records the prototype's time per break. Done before any Rust code |
| 2. Trace | `raison trace` for Python | Matches the trial's line map on rulepack, including subprocesses, and records source reads |
| 3. Breaks | A verdict for one named test, with breaks switched in place | Run on Linux, so all 11 unconditional deletions can run. Flags at least 9 of those 11, judged without the deletable tests present, and wrongly flags at most 1 of the 30 useful ones. At most 0.5 s per break with five workers. Before starting, explain why the trial wrongly flagged one useful test. **Stop and rethink if it fails** |
| 4. CI gate | `raison check` | Replayed on past rulepack PRs, measuring wall time, time per break, false-alarm rate, and flag precision |
| 5. Pre-push | Lite as a pre-push hook | Stays within the budget set from Step 4's times |
| 6. Upkeep | `raison audit`, stored reasons | Finds tests that lost their purpose in rulepack's history, preferring faster tests on overlaps |

### Setting the false-alarm limit (Decided)

Flag precision depends on how many of the judged tests are really useless. With `u` the share of new tests that are useless, `s` the share of those that raison flags, and `f` the false-alarm rate on useful tests:

```text
precision = s·u / (s·u + f·(1 − u))
```

Reaching 85% precision needs `f ≤ 0.15·s·u / (0.85·(1 − u))`. With `s = 0.8`:

| Useless share `u` | Highest `f` for 85% precision |
|---|---|
| 3% (rulepack's existing suite) | about 0.4% |
| 30% | about 6% |

Step 1 measures `u` among tests that PRs add, which is the group the gate judges, and sets the limit from it. With no false alarms among `n` useful tests, the 95% upper bound on `f` is about `3/n`. So 60 tests can show `f` below 5%, and a lower limit needs about `3/limit` tests.

## Known risks

| Risk | Plan |
|---|---|
| **Most flags could be wrong.** Only about 3% of rulepack's existing tests were judged deletable. If new tests are as rarely useless, even a 1% false-alarm rate makes nearly 30% of flags wrong | Step 1 measures the useless share among new tests and sets the false-alarm limit from the 85% precision goal; Step 3 allows at most 1 wrong flag in 30; Step 4 measures flag precision; stay warn-only until `>=85%` precision is proven |
| Unit vs. integration test overlap (e.g. a focused unit test duplicating a broad CLI test) | Show each covering test's file path and runtime; hint when the new test is at least 5× faster; prefer faster tests in `audit` |
| Some useful tests are hard to justify, such as negative/"stays silent" tests with no explicit branch | Show evidence; the agent explains in the PR |
| A test that protects only module-level code (a constant or decorator) cannot earn `keep` in the first version | Such tests are `not-judged`, not flagged; add module-level breaks if Step 1 shows such tests matter |
| Too slow for CI / broad tests hit `no-reason-yet` | Switch breaks without reloading; PR-diff-first and breadth-first ordering; per-test timeout; `<=0.5 s` per break required in Step 3; actionable partial evidence on `no-reason-yet` |
| Switching breaks fails for some code, or the worker leaks state between runs | Self-check before judging; purge and reload modules only as a fallback, chosen in Step 3 |
| The kinds of breaks miss what a test protects | Explain the trial's wrong flag before Step 3; add kinds only when a real case needs one |
| Flaky judged or existing tests | Rerun both judged tests (before `keep`) and existing tests (before `duplicate`); report flaky tests as `unknown` |
| Tests load installed code, not the scratch copy | Self-check before judging; share `.venv` read-only with `PYTHONPATH` and console-script shim override |
| Python reuses stale compiled files | `PYTHONDONTWRITEBYTECODE=1` in scratch copies |
| Tests share a port, database, or external folder | Allow one worker; document the limit |
| Agent tries to game the gate (reading source files, crash-only smoke tests, skipping tests, editing `conftest.py`/`pyproject.toml`) | Source reads detected by audit hook and reported as `unknown (reads source)`; crash-only reasons labelled `keep (crash only)`; skipped tests show as `unknown`; `conftest.py`/`pyproject.toml` edits trigger a report notice; error/log string mutations excluded; parametrized cases judged per case |

## Open questions

1. **Blocking rollout:** whether to enable block mode (exit `1`) after Step 4 proves `>=85%` flag precision, or keep warn-only permanently.
