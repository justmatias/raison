import ael
import ael.ref

# What docs/spec.md promises. Bindings and test gaps live in core/core.k.

ael.Requirement("reason_for_each_test") {
    title = "A reason for each test"
    statement = "A contributor learns whether each new test catches a small bug that no other test does."
}

ael.Requirement("actionable_report") {
    title = "Act on the report"
    statement = "The agent babysitting a pull request can tell from each report line what was found and what to do."
}

ael.Constraint("no_llm") {
    title = "No LLM use"
    category = "policy"
    statement = "raison decides every verdict deterministically and calls no language model."
    scope = [ref.component("core"), ref.component("cli"), ref.component("langs"), ref.component("lang_crates")]
}

ael.Constraint("warn_only") {
    title = "Warn only until proven"
    category = "policy"
    statement = "Flags never fail a build until replays of real pull requests prove at least 85% actionable precision."
    scope = [ref.component("core"), ref.component("cli")]
}

ael.Assumption("inline_switching_suffices") {
    title = "Inline switching is enough"
    statement = "Breaks built into each source file can be switched in place for the Python code raison judges."
    if_broken = "Some breaks stay hidden, so raison must purge and reload modules between them."
}
