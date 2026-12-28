import ael
import ael.ref

ael.Decision("cargo_crate_isolation") {
    title = "Isolate languages in crates"
    statement = "The core, each language, the catalog and the binary are separate Cargo crates."
    rationale = "A new language then needs no change to the core or the binary."
    governs = [ref.component("core"), ref.component("lang_crates"), ref.component("langs"), ref.component("cli")]
}

ael.Decision("thin_runtime") {
    title = "Keep the runtime plugin thin"
    statement = "The runtime plugin reads only tracing config keys from raison.toml (or defaults on onboarding), runs test-runner collection, ignore/narrowing guards, lifecycle hooks, in-function tracing, fixture/subprocess shims and worker shard merging, and writes the merged versioned trace JSON file."
    rationale = "Registry parsing, formatting, scaffolding, verification and ceiling checks then have one owner in Rust."
    governs = [ref.component("python_runtime")]
}

ael.Decision("pure_decision_modules") {
    title = "Keep decisions pure"
    statement = "Config parsing and base-ceiling merging, trace JSON parsing, registry parsing and formatting, registry diffing, verification and report rendering take values and do no I/O."
    rationale = "Tests can then verify config, binding, orphan, skip, liveness, layer, ordering and ceiling checks deterministically without Git, Python or the clock."
    governs = [ref.component("config"), ref.component("trace"), ref.component("registry"), ref.component("diff"), ref.component("verifier"), ref.component("report")]
    motivated_by = [ref.constraint("no_llm")]
}

ael.Decision("trace_verified_registry") {
    title = "Verify a behavior registry from a trace file"
    statement = "raison verifies every test in a versioned trace JSON file against behaviors.toml and caps drift with repo-wide [ceilings], emitting strictly binary pass/fail verdicts without line-overlap hints."
    rationale = "Five CI experiments on rulepack disproved mechanical break search, per-PR growth gates and line-containment hints (1.000 vs 1.000 on issue #679 / audit) while confirming single-pass tracing (~45-80 s) and 156x unit-vs-cli cost gaps."
    governs = [ref.component("core"), ref.component("trace"), ref.component("registry"), ref.component("verifier"), ref.component("report")]
    motivated_by = [ref.requirement("reason_for_each_test"), ref.requirement("actionable_report"), ref.constraint("no_llm"), ref.constraint("blocking_check")]
    rejected_alternatives = {
        inline_break_switching = "Absence of a unique mechanical break reached only 32.6%-36.6% actionable precision and whole-suite audit flagged 60% of tests at 67% precision."
        author_bug_patches = "Author-supplied bug patches were gameable in deterministic CI and hit only 55.6% precision with LLM judges."
        per_pr_growth_gates = "Per-PR test-growth heuristics blocked only 1/9 PRs with duplicate flags while rejecting up to 40% of clean PRs."
        line_overlap_hints = "Line containment and churn could not distinguish redundant from useful tests on issue #679 / audit or PR #720."
    }
}

ael.Decision("function_level_registry_contract") {
    title = "Function-level bindings, module targets and canonical order"
    statement = "behaviors.toml binds at test-function level (e.g. file.py::fn or file.py::TestClass::fn) with required cases=N when N>1 (skipped for collection-skipped files), defaults to repo-relative POSIX module targets (optional path:qualname), takes target union and max layer across executed cases, requires unique normalized summaries, keeps ceilings out of behaviors.toml, and enforces canonical sort order (targets[0] or '~', behavior_id)."
    rationale = "Function bindings avoid positional parametrize ID drift, module targets keep refactor breakage low (0%-4.9% estimated across 5 rulepack refactors), and target-grouped canonical order puts sibling behaviors adjacent in diffs."
    governs = [ref.component("registry"), ref.component("verifier")]
    motivated_by = [ref.requirement("reason_for_each_test"), ref.constraint("no_silent_bypasses")]
    rejected_alternatives = {
        default_per_case_bindings = "Positional pytest IDs like [case0] shift on insertion and cause spurious orphans."
        default_function_targets = "Slightly higher refactor churn for marginal liveness gain; path:qualname stays opt-in."
    }
}

ael.Decision("strict_initial_ratchet") {
    title = "Init scaffolds a strict ceiling ratchet"
    statement = "raison init selects up to 2 high-IDF source targets sorted by (is_init_file, doc_freq, path) (preferring non-__init__ files), disambiguates colliding summaries via class name, file stem then numeric suffix, emits deselected=true or allow-skip (plus no-target-reason when zero source functions ran) for partial/full deselected, skipped or empty-target tests, and sets max-cli-behaviors, max-unverified-behaviors, max-behaviors and max-cases to exact observed counts while leaving max-test-source-ratio opt-in."
    rationale = "An immediate raison check on the same trace (or a fresh trace on the same machine) after raison init passes with zero errors, enforces a clear 1-in-1-out ratchet from day one with no magic headroom numbers, and avoids noisy ratio failures on small or shrinking repos."
    governs = [ref.component("registry"), ref.component("config")]
    motivated_by = [ref.constraint("no_silent_bypasses")]
}

ael.Decision("runtime_monitoring_tracing") {
    title = "Trace with sys.monitoring and single-pass collection"
    statement = "The Python pytest11 plugin activates on --raison-trace=<file>, traces in-function execution via Python 3.12+ sys.monitoring and child sitecustomize.py shims injected in pytest_configure, hooks pytest_collection_modifyitems, pytest_deselected and pytest_collectreport in the same run, flags effective ignore options outside ignore-tests and narrowed test invocations, tracks active fixture stacks plus FixtureRequest.getfixturevalue dependencies, and merges xdist worker shards into one deterministic trace JSON file."
    rationale = "Single-pass collection sees addopts/PYTEST_ADDOPTS filters, in-function tracing avoids import-order noise across xdist workers, fixture-dependency tracking makes setup CLI attribution deterministic, and controller-side merging yields one self-contained trace artifact."
    governs = [ref.component("python_runtime")]
    motivated_by = [ref.invariant("user_tree_never_mutated"), ref.invariant("deterministic_attribution"), ref.constraint("no_silent_bypasses")]
    assumes = [ref.assumption("python_312_monitoring")]
    rejected_alternatives = {
        source_rewriting_scratch_pool = "Rewriting source files in scratch copies added complexity for break switching that Option C does not use."
        separate_collect_only_pass = "Running pytest --collect-only -q missed -m/-k and --ignore filters configured in addopts."
    }
}

ael.Decision("base_ceilings_only") {
    title = "Read only [ceilings] from merge-base with delta exemptions"
    statement = "Under --base <ref> --base-config, raison loads only [ceilings] from merge-base(<ref>, HEAD):raison.toml and all other keys from the working tree (falling back to PR ceilings with a notice when raison.toml is absent on base; rejecting --base-config without --base with exit 2); whenever --base <ref> is set, PRs pass an already-exceeded ceiling on delta<=0 and pass max-test-source-ratio when source_net<0 and test_net<=0. Base max-unverified-behaviors counts base entries already declaring deselected=true, allow-skip or an excluding platforms list whose test is still present with zero executed cases."
    rationale = "Prevents a PR from exceeding and raising a ceiling at once without deadlocking refactors, first-PR onboarding or parallel merges, prevents inflating the base unverified count by adding skips on the PR, and lets pre-push (raison check --trace <file> --base origin/main) pass when main is temporarily over ceiling."
    governs = [ref.component("config"), ref.component("repo"), ref.component("verifier")]
    motivated_by = [ref.constraint("blocking_check"), ref.constraint("no_silent_bypasses")]
    rejected_alternatives = {
        full_base_config = "Reading source, tests, ignore-tests or cli-commands from base deadlocks PRs that restructure paths or rename commands."
    }
}

ael.Decision("decoupled_trace_file") {
    title = "Decouple test execution via a versioned trace file"
    statement = "Users run their own test command once with the language tracer plugin (pytest --raison-trace=<file>) and pass the emitted versioned trace JSON file to raison init, trace and check; raison never spawns or wraps a test runner."
    rationale = "Avoids double CI test runs, works natively inside existing uv/poetry/tox/nox/Docker environments without virtualenv injection, keeps raison-core pure and fast, and lets new languages plug in by emitting the same trace JSON format."
    governs = [ref.interface("trace_format"), ref.component("trace"), ref.component("python_runtime")]
    rejected_alternatives = {
        wrapped_test_command = "Invoking test-command from Rust forced double CI runs or replacing existing pytest steps, complicated cross-OS virtualenv/plugin injection, and coupled raison-core to process orchestration."
    }
}

ael.Decision("manifests_in_language_crates") {
    title = "Manifests stay with languages"
    statement = "A language's runtime manifest and lockfile live in its crate, never at the repository root."
    rationale = "The root then holds only the Cargo workspace and repo-wide tooling."
    governs = [ref.component("lang_crates")]
}
