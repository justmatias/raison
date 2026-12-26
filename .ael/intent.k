import ael
import ael.impl
import ael.ref

# Core intent from docs/spec.md. No product code exists yet, so each claim
# carries a Gap. Replace a Gap with `verified_by` in the PR that adds its test.

ael.Requirement("reason_for_each_test") {
    title = "A reason for each test"
    statement = "raison asks each new test for a small bug that it catches and no other test does."
}

ael.Invariant("user_tree_never_mutated") {
    title = "The user's tree is untouched"
    statement = "Breaks and test runs happen only in scratch copies; raison never writes into the user's working tree."
    category = "safety"
    scope = [ref.component("core"), ref.component("lang_python")]
}

ael.Constraint("no_llm") {
    title = "No LLM use"
    statement = "raison decides every verdict deterministically and calls no language model."
    category = "policy"
    scope = [ref.component("core"), ref.component("cli"), ref.component("langs"), ref.component("lang_crates")]
}

ael.Constraint("warn_only") {
    title = "Warn only until proven"
    statement = "Flags never fail a build until replays of real pull requests prove at least 85% actionable precision."
    category = "policy"
    scope = [ref.component("core"), ref.component("cli")]
}

impl.Bind(ref.requirement("reason_for_each_test")) {
    unverified = [impl.Gap {reason = "No verdict code exists yet, so no test judges anything."}]
}

impl.Bind(ref.invariant("user_tree_never_mutated")) {
    unverified = [impl.Gap {reason = "No test yet compares the user's tree before and after a run."}]
}

impl.Bind(ref.constraint("no_llm")) {
    unverified = [impl.Gap {reason = "Only imports of the listed SDKs fail the check; HTTP calls and unlisted SDKs pass."}]
}

impl.Bind(ref.constraint("warn_only")) {
    unverified = [impl.Gap {reason = "No test yet asserts exit 0 when tests are flagged."}]
}
