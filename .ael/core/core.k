import ael
import ael.impl
import ael.ref

ael.Interface("language") {
    title = "Language seam"
    mechanism = "plugin"
    statement = "A language crate supplies path normalization, source and test line counting, harness notices and behavior naming."
    description = "Defined in crates/raison-core/src/lang.rs."
}

ael.Interface("test_runner") {
    title = "Execution seam"
    mechanism = "plugin"
    statement = "A runner invokes test-command with the runtime plugin and returns merged per-test traces behind a language-agnostic protocol."
    description = "Defined in crates/raison-core/src/runner.rs."
}

ael.Invariant("user_tree_never_mutated") {
    title = "User source and tests untouched"
    category = "safety"
    statement = "raison check and trace never write repository files, and init and fmt write only raison.toml or behaviors.toml."
    description = "Tracing uses runtime instrumentation with no source rewriting or scratch-copy mutation pool; init refuses to overwrite existing files without --force."
    scope = [ref.component("core"), ref.component("lang_python")]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares repository files before and after check, trace, init and fmt."}]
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
