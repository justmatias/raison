import ael
import ael.ref

ael.Decision("cargo_crate_isolation") {
    title = "Isolate languages in crates"
    statement = "The core, each language, the catalog and the binary are separate Cargo crates."
    rationale = "A new language then needs no change to the core or the binary."
    governs = [ref.component("core"), ref.component("lang_crates"), ref.component("langs"), ref.component("cli")]
    motivated_by = [ref.requirement("pluggable_languages")]
}

ael.Decision("thin_runtime") {
    title = "Keep runtime plugins thin"
    statement = "A language's runtime plugin only records the test run and writes the trace file, and never reads the registry or judges a test."
    description = "It reads only tracing config keys from raison.toml (or defaults on onboarding) and runs test-runner collection, ignore/narrowing guards, lifecycle hooks, in-function tracing, fixture/subprocess shims and worker shard merging."
    rationale = "Registry parsing, formatting, scaffolding, verification and ceiling checks then have one owner in Rust."
    governs = [ref.component("lang_crates")]
    motivated_by = [ref.requirement("pluggable_languages")]
}

ael.Decision("pure_decision_modules") {
    title = "Keep decisions pure"
    statement = "Path normalization, the language seam types, config parsing and base-ceiling merging, trace JSON parsing, registry parsing and formatting, registry diffing, verification and report rendering take values and do no I/O."
    rationale = "Tests can then verify config, binding, orphan, skip, liveness, layer, ordering and ceiling checks deterministically without Git, Python or the clock."
    governs = [
        ref.component("paths"), ref.component("lang"), ref.component("config"), ref.component("trace")
        ref.component("registry"), ref.component("diff"), ref.component("verifier"), ref.component("report")
    ]
    motivated_by = [ref.constraint("no_llm")]
}

ael.Decision("trace_verified_registry") {
    title = "Verify the registry from a trace"
    statement = "raison verifies every traced test against behaviors.toml, caps drift with repo-wide [ceilings] and gives only binary verdicts, without line-overlap hints."
    rationale = "Five CI experiments on rulepack disproved mechanical break search, per-PR growth gates and line-containment hints (1.000 vs 1.000 on issue #679 / audit) while confirming single-pass tracing (~45-80 s) and 156x unit-vs-cli cost gaps."
    governs = [ref.component("core"), ref.component("trace"), ref.component("registry"), ref.component("verifier"), ref.component("report")]
    motivated_by = [
        ref.requirement("reason_for_each_test"), ref.requirement("bounded_suite"), ref.requirement("actionable_report")
        ref.constraint("no_llm"), ref.constraint("blocking_check")
    ]
    assumes = [ref.assumption("reviewed_policy_files")]
    rejected_alternatives = {
        inline_break_switching = "Absence of a unique mechanical break reached only 32.6%-36.6% actionable precision and whole-suite audit flagged 60% of tests at 67% precision."
        author_bug_patches = "Author-supplied bug patches were gameable in deterministic CI and hit only 55.6% precision with LLM judges."
        per_pr_growth_gates = "Per-PR test-growth heuristics blocked only 1/9 PRs with duplicate flags while rejecting up to 40% of clean PRs."
        line_overlap_hints = "Line containment and churn could not distinguish redundant from useful tests on issue #679 / audit or PR #720."
    }
}

ael.Decision("function_level_registry_contract") {
    title = "Bind test functions to modules"
    statement = "behaviors.toml binds each test function to repo-relative module targets and keeps its entries in canonical target order."
    description = "A test is the ID its tracer emits, without a case suffix, such as file.py::TestClass::fn for pytest. The core compares it as opaque text and gets its file, groups and name from interface.language. cases=N is required when N>1 (skipped for collection-skipped files). Targets are POSIX paths, optionally path:qualname. raison takes the target union and the highest layer (unit < tool < cli) across executed cases. Normalized summaries are unique, ceilings stay out of behaviors.toml, and entries sort by (targets[0] or '~', behavior_id)."
    rationale = "Function bindings avoid positional parametrize ID drift, module targets keep refactor breakage low (0%-4.9% estimated across 5 rulepack refactors), and target-grouped canonical order puts sibling behaviors adjacent in diffs."
    governs = [ref.component("registry"), ref.component("verifier"), ref.interface("registry_format")]
    motivated_by = [ref.requirement("reason_for_each_test"), ref.constraint("no_silent_bypasses")]
    rejected_alternatives = {
        default_per_case_bindings = "Positional pytest IDs like [case0] shift on insertion and cause spurious orphans."
        default_function_targets = "Slightly higher refactor churn for marginal liveness gain; path:qualname stays opt-in."
    }
}

ael.Decision("raison_folder") {
    title = "Keep raison files in one folder"
    statement = "raison reads raison.toml and behaviors.toml only from .raison/ at the repository root, and no setting moves them."
    description = "Traces go to .raison/traces/ by convention, which .raison/.gitignore excludes from Git. ripgrep skips dot folders by default, so a search for a module's behaviors needs --hidden."
    rationale = "A fixed path needs no setting, keeps the repository root clean and lets one CODEOWNERS rule cover both files."
    governs = [ref.component("repo"), ref.interface("registry_format"), ref.interface("config_format"), ref.component("engine").operation("init")]
    motivated_by = [ref.invariant("user_tree_never_mutated")]
    assumes = [ref.assumption("reviewed_policy_files")]
    rejected_alternatives = {
        root_files = "Files at the root are easier to notice, but they add clutter and need one CODEOWNERS rule each."
        registry_setting = "A configurable registry path gives readers and tools two places to look for no benefit once the folder is fixed."
        root_gitignore_entry = "Adding the entry to the root .gitignore would make raison edit a file that it does not own."
    }
}

ael.Decision("strict_initial_ratchet") {
    title = "Init scaffolds a strict ceiling ratchet"
    statement = "raison init sets every ceiling to the exact observed count and declares every existing skip, deselection and empty target."
    description = "The ceilings are max-cli-behaviors, max-unverified-behaviors, max-behaviors and max-cases. Init selects up to 2 high-IDF source targets sorted by (is_index_file, doc_freq, path), where interface.language recognizes index files. It disambiguates colliding summaries via enclosing group, file stem then numeric suffix, taking the first two from interface.language. It emits deselected=true or allow-skip for fully or partially deselected or skipped tests, plus no-target-reason when zero source functions ran."
    rationale = "An immediate raison check on the same trace (or a fresh trace on the same machine) after raison init passes with zero errors, and enforces a clear 1-in-1-out ratchet from day one with no magic headroom numbers."
    governs = [ref.component("registry"), ref.component("config"), ref.component("engine").operation("init")]
    motivated_by = [ref.requirement("adopt_existing_suite"), ref.requirement("bounded_suite"), ref.constraint("no_silent_bypasses")]
}

ael.Decision("base_ceilings_only") {
    title = "Read only ceilings from merge-base"
    statement = "Under --base-config, raison reads only [ceilings] from the merge-base .raison/raison.toml and every other key from the working tree."
    description = "The merge-base is merge-base(<ref>, HEAD) for --base <ref>, and --base-config without --base exits 2. Only [ceilings] has to be readable on base. When it is not, or raison.toml is absent there, raison uses the pull request's ceilings and prints a notice."
    rationale = "Prevents a PR from exceeding and raising a ceiling at once without deadlocking refactors or first-PR onboarding."
    governs = [ref.component("config"), ref.component("repo"), ref.component("verifier")]
    motivated_by = [ref.requirement("bounded_suite"), ref.constraint("blocking_check"), ref.constraint("no_silent_bypasses")]
    assumes = [ref.assumption("reviewed_policy_files")]
    rejected_alternatives = {
        full_base_config = "Reading source, tests, ignore-tests or cli-commands from base deadlocks PRs that restructure paths or rename commands."
    }
}

ael.Decision("base_delta_exemptions") {
    title = "Exempt changes that add no drift"
    statement = "With --base, a change passes a ceiling that base already exceeds when it does not increase the count."
    description = "The base count for max-unverified-behaviors covers base entries that already declare deselected=true, allow-skip or an excluding platforms list and whose test is still present with zero executed cases. When behaviors.toml cannot be read on base, raison skips the behavior diff, grants no exemption and prints a notice."
    rationale = "Avoids deadlocking refactors or parallel merges, prevents inflating the base unverified count by adding skips on the PR, and lets pre-push (raison check --trace <file> --base origin/main) pass when main is temporarily over ceiling."
    governs = [ref.component("repo"), ref.component("verifier")]
    motivated_by = [ref.requirement("bounded_suite"), ref.constraint("no_silent_bypasses")]
}

ael.Decision("decoupled_trace_file") {
    title = "Decouple execution through a trace file"
    statement = "Users run their own test command once with a tracer plugin and pass the trace file to raison, which never spawns or wraps a test runner."
    description = "For Python the command is pytest --raison-trace=<file>. raison init, trace and check read the same file."
    rationale = "Avoids double CI test runs, works natively inside existing language toolchains and containers without runtime injection, keeps raison-core pure and fast, and lets new languages plug in by emitting the same trace JSON format."
    governs = [ref.interface("trace_format"), ref.component("trace"), ref.component("lang_crates")]
    motivated_by = [ref.requirement("pluggable_languages")]
    assumes = [ref.assumption("fresh_ci_trace")]
    rejected_alternatives = {
        wrapped_test_command = "Invoking test-command from Rust forced double CI runs or replacing existing test steps, complicated cross-OS runtime/plugin injection, and coupled raison-core to process orchestration."
    }
}

ael.Decision("manifests_in_language_crates") {
    title = "Manifests stay with languages"
    statement = "A language's runtime manifest and lockfile live in its crate, never at the repository root."
    rationale = "The root then holds only the Cargo workspace and repo-wide tooling."
    governs = [ref.component("lang_crates")]
}

ael.Tradeoff("deterministic_verdicts_vs_semantic_judgment") {
    title = "Deterministic verdicts versus semantic judgment"
    statement = "Judging tests only from traces and declarations keeps verdicts reproducible but leaves redundancy and honest summaries to human review."
    description = "Tight ceilings, canonical target-grouped diffs and CODEOWNERS limit gaming. Complexity linters and registry review limit assertion cramming. Target liveness catches moved or removed code but not live duplicates: 16 of the 17 tests deleted in rulepack PR #720 still had live targets."
    rationale = "In the rulepack experiments a gaming agent passed CI 5 out of 5 times, and a blind LLM review of the diffs caught 60% of those cases at 60% precision."
    via = [ref.component("verifier")]
    sides = [
        ael.TradeoffSide {
            item = ref.constraint("no_llm")
            direction = "improves"
            explanation = "The same trace, registry and configuration always give the same verdict."
        }
        ael.TradeoffSide {
            item = ref.requirement("reason_for_each_test")
            direction = "degrades"
            explanation = "Live duplicates, invented summaries and unrelated assertions crammed into one test all pass while the suite is below its ceilings."
        }
    ]
    assumes = [ref.assumption("reviewed_policy_files")]
}
