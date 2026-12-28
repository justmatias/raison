import ael
import ael.impl
import ael.ref

ael.Interface("language") {
    title = "Language seam"
    mechanism = "plugin"
    statement = "A language crate supplies repository-relative POSIX path normalization, physical source and test .py line counting (excluding ignore-tests), harness/workflow notices and behavior naming."
    description = "Defined in crates/raison-core/src/lang.rs."
}

ael.Interface("trace_format") {
    title = "Versioned trace file protocol"
    mechanism = "format"
    statement = "A language tracer plugin emits a versioned JSON trace file carrying pre-deselection counts, collection-skipped files, ignore/narrowing errors, per-case outcomes, reached in-function targets, observed layers and durations, which raison-core parses without invoking any test runner."
    description = "Defined in crates/raison-core/src/trace.rs and produced by language plugins such as pytest --raison-trace=<file>."
}

ael.Invariant("user_tree_never_mutated") {
    title = "User source and tests untouched"
    category = "safety"
    statement = "raison check and trace never write repository files, init and fmt write only raison.toml or behaviors.toml (with init refusing to overwrite existing files without --force), and the tracer plugin writes only the requested --raison-trace output file plus temporary shards cleaned up on exit."
    description = "Tracing uses runtime instrumentation with no source rewriting or scratch-copy mutation pool."
    scope = [ref.component("core"), ref.component("python_runtime")]
}

ael.Invariant("deterministic_attribution") {
    title = "Deterministic target and layer attribution"
    category = "consistency"
    statement = "Target liveness records only in-function/method call-phase execution (never module-level import or class-body code), and layer classification defines cli as a project CLI launch seen by the Popen hook or child shim in call or any static/dynamic (getfixturevalue) fixture across all scopes (attributed to every dependent test across xdist workers), tool as any other subprocess in call (fixture external-tool setup exempt), and unit as neither."
    description = "Uses per-test cache_clear() unless clear-caches=false, active fixture stacks, child sitecustomize.py shims injected in pytest_configure (plus cli-commands basename and python -m fallback), xdist controller merging with deterministic sorting, and final-attempt retention on reruns. Unhooked spawn APIs and isolated children are documented in .ael/README.md."
    scope = [ref.component("python_runtime")]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares repository files before and after check, trace, init and fmt."}]
}

impl.Bind(ref.invariant("deterministic_attribution")) {
    unverified = [impl.Gap {reason = "No xdist or module/dynamic fixture tracing test exists yet in the Python runtime."}]
}

impl.Bind(ref.requirement("reason_for_each_test")) {
    unverified = [impl.Gap {reason = "No verifier or registry code exists yet."}]
}

impl.Bind(ref.requirement("actionable_report")) {
    unverified = [impl.Gap {reason = "No report code exists yet."}]
}

impl.Bind(ref.constraint("no_llm")) {
    unverified = [impl.Gap {reason = "Nothing checks for model calls, so review does."}]
}

impl.Bind(ref.constraint("blocking_check")) {
    unverified = [impl.Gap {reason = "No CLI or verifier test yet asserts exit codes 0, 1 and 2."}]
}

impl.Bind(ref.constraint("no_silent_bypasses")) {
    unverified = [impl.Gap {reason = "No verifier or runtime test yet enforces skip, deselection, empty-target and exact-layer rules."}]
}
