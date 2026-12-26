import ael
import ael.impl
import ael.ref

# The core's seams and invariant, and the promises no test proves yet. Replace a
# Gap with `verified_by` in the pull request that adds its test.

ael.Interface("language") {
    title = "Static language seam"
    mechanism = "plugin"
    statement = "A language crate supplies break rewriting, test extraction, harness notices and scratch overlays."
    description = "Defined in crates/raison-core/src/lang.rs."
}

ael.Interface("test_runner") {
    title = "Execution seam"
    mechanism = "plugin"
    statement = "A runner validates, traces and runs tests in the target runtime behind a language-agnostic protocol."
    description = "Defined in crates/raison-core/src/runner.rs."
}

ael.Invariant("user_tree_never_mutated") {
    title = "The user's tree is untouched"
    category = "safety"
    statement = "Breaks and test runs happen only in scratch copies; raison never writes into the user's working tree."
    scope = [ref.component("core"), ref.component("lang_python")]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares the user's tree before and after a run."}]
}

impl.Bind(ref.requirement("reason_for_each_test")) {
    unverified = [impl.Gap {reason = "No verdict code exists yet, so no test judges anything."}]
}

impl.Bind(ref.requirement("actionable_report")) {
    unverified = [impl.Gap {reason = "No report code exists yet."}]
}

impl.Bind(ref.constraint("no_llm")) {
    unverified = [impl.Gap {reason = "Nothing checks for model calls, so review does."}]
}

impl.Bind(ref.constraint("warn_only")) {
    unverified = [impl.Gap {reason = "No test yet asserts exit 0 when tests are flagged."}]
}
