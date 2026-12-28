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
    statement = "A language's runtime plugin holds only pytest collection and lifecycle hooks, sys.monitoring tracing, subprocess shims and JSON trace emission."
    rationale = "Registry parsing, formatting, scaffolding, verification and ceiling checks then have one owner in Rust."
    governs = [ref.component("python_runtime")]
}

ael.Decision("pure_decision_modules") {
    title = "Keep decisions pure"
    statement = "Registry parsing and formatting, registry diffing, verification and report rendering take values and do no I/O."
    rationale = "Tests can then verify all seven checks, canonical ordering and ceiling exemptions without Git, Python or the clock."
    governs = [ref.component("registry"), ref.component("diff"), ref.component("verifier"), ref.component("report")]
    motivated_by = [ref.constraint("no_llm")]
}

ael.Decision("trace_verified_registry") {
    title = "Verify a behavior registry by tracing"
    statement = "raison verifies every test against behaviors.toml in one traced suite run and caps drift with repo-wide [ceilings]."
    rationale = "Five CI experiments on rulepack disproved mechanical break search and per-PR growth gates while confirming single-pass tracing (~45-80 s) and 156x layer cost gaps."
    governs = [ref.component("core"), ref.component("registry"), ref.component("verifier")]
    motivated_by = [ref.requirement("reason_for_each_test"), ref.constraint("no_llm"), ref.constraint("blocking_check")]
    rejected_alternatives = {
        inline_break_switching = "Absence of a unique mechanical break reached only 32.6%-36.6% actionable precision and whole-suite audit flagged 60% of tests at 67% precision."
        author_bug_patches = "Author-supplied bug patches were gameable in deterministic CI and hit only 55.6% precision with LLM judges."
        per_pr_growth_gates = "Per-PR test-growth heuristics blocked only 1/9 PRs with duplicate flags while rejecting up to 40% of clean PRs."
    }
}

ael.Decision("runtime_monitoring_tracing") {
    title = "Trace with sys.monitoring without rewriting"
    statement = "The Python plugin traces in-function execution via Python 3.12+ sys.monitoring and child sitecustomize.py shims without rewriting source files or scratch copies."
    rationale = "Zero-rewrite tracing leaves user files untouched, avoids import-order noise by ignoring module-level execution, and attributes fixture CLI launches across xdist workers."
    governs = [ref.component("lang_python"), ref.component("python_runtime")]
    motivated_by = [ref.invariant("user_tree_never_mutated")]
    assumes = [ref.assumption("python_312_monitoring")]
    rejected_alternatives = {
        source_rewriting_scratch_pool = "Rewriting source files in scratch copies added complexity for break switching that Option C does not use."
    }
}

ael.Decision("base_ceilings_only") {
    title = "Read only [ceilings] from merge-base"
    statement = "Under --base <ref> --base-config, raison loads [ceilings] from merge-base(<ref>, HEAD):raison.toml and all other settings from the working tree."
    rationale = "Blocks a PR from exceeding and raising a ceiling in one change without deadlocking PRs that rename source directories or adjust test-command."
    governs = [ref.component("config"), ref.component("repo"), ref.component("verifier")]
    rejected_alternatives = {
        full_base_config = "Reading source, test-command or cli-commands from base deadlocks PRs that restructure source paths or update runner options."
    }
}

ael.Decision("two_runner_adapters") {
    title = "Two runner adapters"
    statement = "The execution seam has a Python adapter and an in-memory fake from the first version."
    rationale = "Scaffolding, verification, ceiling exemptions and error handling then run deterministically without Python."
    governs = [ref.interface("test_runner")]
}

ael.Decision("manifests_in_language_crates") {
    title = "Manifests stay with languages"
    statement = "A language's runtime manifest and lockfile live in its crate, never at the repository root."
    rationale = "The root then holds only the Cargo workspace and repo-wide tooling."
    governs = [ref.component("lang_crates")]
}
