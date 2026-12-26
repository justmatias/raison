import ael
import ael.impl
import ael.ref

# The core's seams and the invariant it guards.

ael.Invariant("user_tree_never_mutated") {
    title = "The user's tree is untouched"
    statement = "Breaks and test runs happen only in scratch copies; raison never writes into the user's working tree."
    category = "safety"
    scope = [ref.component("core"), ref.component("lang_python")]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares the user's tree before and after a run."}]
}

ael.Interface("language") {
    title = "Static language seam"
    statement = "Isolates grammars, break rewriting, test extraction, harness notices and scratch overlays behind one trait."
    mechanism = "plugin"
    description = "Trait raison_core::lang::Language, defined in crates/raison-core/src/lang.rs."
}

ael.Interface("test_runner") {
    title = "Execution seam"
    statement = "Isolates target-runtime execution behind a language-agnostic protocol."
    mechanism = "plugin"
    description = "Traits TestRunner and WorkerSession, defined in crates/raison-core/src/runner.rs."
}
