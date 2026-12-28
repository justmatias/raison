import ael
import ael.impl
import ael.ref

ael.Interface("language") {
    title = "Language seam"
    mechanism = "plugin"
    statement = "A language crate supplies source and test file line counting (excluding ignore-tests), language harness notices and default behavior naming from test IDs."
    description = "Defined in crates/raison-core/src/lang.rs."
}

ael.Interface("trace_format") {
    title = "Versioned trace file protocol"
    mechanism = "format"
    statement = "A language tracer plugin emits a versioned JSON trace file carrying pre-deselection counts, collection-skipped files, ignore/narrowing errors, per-case outcomes, reached in-function targets, observed layers and durations, which raison-core parses without invoking any test runner."
    description = "Defined in crates/raison-core/src/trace.rs and implemented by each language's runtime tracer plugin."
}

ael.Invariant("user_tree_never_mutated") {
    title = "User source and tests untouched"
    category = "safety"
    statement = "raison check and trace never write repository files, init and fmt write only raison.toml or behaviors.toml (with init refusing to overwrite existing files without --force), and a language tracer plugin writes only the requested trace output file plus temporary shards cleaned up on exit."
    description = "Tracing uses runtime instrumentation with no source rewriting or scratch-copy mutation pool."
    scope = [ref.component("core"), ref.component("lang_crates")]
}

ael.Invariant("deterministic_attribution") {
    title = "Deterministic target and layer attribution"
    category = "consistency"
    statement = "Target liveness records only in-function/method call-phase execution (never module-level import or load code), and layer classification defines cli as a project CLI launch observed in call or any depended-on fixture or setup across all scopes (attributed deterministically to every dependent test across parallel workers), tool as any other subprocess in call (fixture external-tool setup exempt), and unit as neither."
    description = "Each language runtime defines its tracing, cache-clearing, fixture attribution, subprocess shim, rerun retention and worker-merging mechanics (for Python, see .ael/languages/python.k and .ael/README.md)."
    scope = [ref.component("lang_crates")]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares repository files before and after check, trace, init and fmt."}]
}

impl.Bind(ref.invariant("deterministic_attribution")) {
    unverified = [impl.Gap {reason = "No parallel-worker or shared/dynamic fixture tracing test exists yet."}]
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
