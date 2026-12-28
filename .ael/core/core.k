import ael
import ael.impl
import ael.ref

ael.Interface("language") {
    title = "Language seam"
    mechanism = "plugin"
    statement = "A language crate supplies index-file recognition, harness notices, test ID parsing and default behavior names."
    description = "Defined in crates/raison-core/src/lang.rs. An index file only re-exports or groups other modules, such as Python's __init__.py, and raison init avoids it as a target. Parsing splits a test ID into its file, enclosing groups such as classes, and test name."
}

ael.Interface("trace_format") {
    title = "Versioned trace file protocol"
    mechanism = "format"
    statement = "A language tracer plugin emits one versioned JSON file that raison-core parses without invoking any test runner."
    compatibility = "None promised before raison 1.0."
    description = "The file carries the OS that ran the tests, the tracing settings the run used, pre-deselection counts, collection-skipped files, ignore and narrowing errors, per-case outcomes, reached in-function targets, observed layers and durations. raison refuses an unsupported schema version and exits 2. Defined in crates/raison-core/src/trace.rs and implemented by each language's runtime tracer plugin."
}

ael.Interface("registry_format") {
    title = "Behavior registry file"
    mechanism = "format"
    statement = ".raison/behaviors.toml maps each behavior ID to a summary, a test, its source targets and one layer."
    compatibility = "None promised before raison 1.0."
    description = "Optional keys are cases, platforms, allow-skip, deselected and no-target-reason. decision.function_level_registry_contract holds the binding and ordering rules."
}

ael.Interface("config_format") {
    title = "Configuration file"
    mechanism = "format"
    statement = ".raison/raison.toml names the source and test paths, the project's CLI commands and the repo-wide [ceilings]."
    compatibility = "None promised before raison 1.0."
    description = "Paths are relative to the repository root, the directory that holds .raison/. Tracer plugins read only source, tests, ignore-tests and cli-commands, and use defaults when the file is absent. There is no test-command key, because raison never runs the tests, and no registry key, because decision.raison_folder fixes that path."
}

ael.Invariant("user_tree_never_mutated") {
    title = "User source and tests untouched"
    category = "safety"
    statement = "raison writes only its own files in .raison/, and only through init and fmt, and a tracer plugin writes only the requested trace file."
    description = "check and trace write no repository file, fmt writes only behaviors.toml, and init writes raison.toml, behaviors.toml and .raison/.gitignore. Init refuses to overwrite existing files without --force and never edits the root .gitignore. A tracer removes its temporary shards and child-process shims on exit. Tracing uses runtime instrumentation with no source rewriting or scratch-copy mutation pool."
    scope = [ref.component("core"), ref.component("cli"), ref.component("lang_crates")]
}

ael.Invariant("in_function_liveness") {
    title = "Only executed functions count"
    category = "consistency"
    statement = "A target counts as reached only when a test's call phase executes code inside one of its functions or methods."
    description = "Functions that child processes run during the call phase count. Module-level import code, class bodies and fixture setup or teardown, including the child processes they start, never count, so an import alone cannot keep a behavior alive."
    scope = [ref.component("lang_crates")]
}

ael.Invariant("observed_layers") {
    title = "Layers come from observed processes"
    category = "consistency"
    statement = "A test is cli when it or a fixture it depends on launches the project CLI, tool when its call phase starts any other subprocess, and unit otherwise."
    description = "A subprocess launches the project CLI when it runs a function under source or its command matches cli-commands. Fixtures count in every scope, static or dynamic, and a CLI launch in a fixture raises the layer without adding targets. An external tool started during fixture setup does not raise the layer."
    scope = [ref.component("lang_crates")]
}

ael.Invariant("deterministic_attribution") {
    title = "Deterministic target and layer attribution"
    category = "consistency"
    statement = "A test gets the same targets and layer whatever the test order, the selected subset or the parallel worker that runs it."
    description = "A CLI launch in a shared fixture is attributed to every dependent test, not only to the first one that triggers it. Each language runtime defines its tracing, cache-clearing, fixture attribution, subprocess shim, rerun retention and worker-merging mechanics (for Python, see .ael/languages/python.k and .ael/README.md)."
    scope = [ref.component("lang_crates")]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares repository files before and after check, trace, init and fmt."}]
}

impl.Bind(ref.invariant("in_function_liveness")) {
    unverified = [impl.Gap {reason = "No tracing test yet shows that imports, class bodies and fixture code leave a target unreached."}]
}

impl.Bind(ref.invariant("observed_layers")) {
    unverified = [impl.Gap {reason = "No tracing test yet classifies a unit, a tool and a cli test."}]
}

impl.Bind(ref.invariant("deterministic_attribution")) {
    unverified = [impl.Gap {reason = "No parallel-worker or shared/dynamic fixture tracing test exists yet."}]
}

impl.Bind(ref.requirement("reason_for_each_test")) {
    unverified = [impl.Gap {reason = "No verifier or registry code exists yet."}]
}

impl.Bind(ref.requirement("bounded_suite")) {
    unverified = [impl.Gap {reason = "No ceiling check exists yet."}]
}

impl.Bind(ref.requirement("adopt_existing_suite")) {
    unverified = [impl.Gap {reason = "No test yet runs raison init and raison check on the same trace."}]
}

impl.Bind(ref.requirement("pluggable_languages")) {
    unverified = [impl.Gap {reason = "Python is the only target language, so no second one has tested the seam."}]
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
