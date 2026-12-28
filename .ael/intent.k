import ael
import ael.ref

ael.Requirement("reason_for_each_test") {
    title = "A verified behavior for each test"
    statement = "Every test function binds 1-to-1 to a behavior in behaviors.toml, and its trace confirms the declared targets and layer."
    description = "Tests are counted before deselection. Each behavior binds a collected or collection-skipped test and targets that exist under source. raison check also verifies orphans, case counts, summaries, skips and canonical order."
}

ael.Requirement("bounded_suite") {
    title = "A suite that cannot drift"
    statement = "Repo-wide ceilings cap cli behaviors, unverified behaviors, total behaviors, total cases and, optionally, the test-to-source line ratio."
    description = "At a ceiling, an author consolidates tests, removes a stale one or moves a slow cli test down to unit or tool."
}

ael.Requirement("adopt_existing_suite") {
    title = "Adopt raison on an existing suite"
    statement = "One trace of a passing suite is enough to scaffold a registry and configuration that raison check accepts."
}

ael.Requirement("pluggable_languages") {
    title = "Plug in a target language"
    statement = "A new target language needs a language crate, a tracer for its test runner and a catalog entry, with no change to core or CLI code."
    description = "The crate implements interface.language. The tracer emits interface.trace_format, and each further test runner needs its own tracer."
}

ael.Requirement("actionable_report") {
    title = "Act on the report"
    statement = "raison check returns a binary verdict that names each failing test, behavior, target, layer or ceiling and what clears it."
    description = "The report also shows not-verified counts, behavior diffs and harness, config and workflow notices. It gives no line-overlap hints."
}

ael.Constraint("no_llm") {
    title = "No LLM use"
    category = "policy"
    statement = "raison decides every verdict deterministically and calls no language model."
    scope = [ref.component("core"), ref.component("cli"), ref.component("langs"), ref.component("lang_crates")]
}

ael.Constraint("blocking_check") {
    title = "Block violations and refuse unjudgeable runs"
    category = "policy"
    statement = "raison check exits 0 when every check passes, 1 on any violation, and 2 without registry verdicts when it cannot judge the run."
    description = "Violations cover binding, orphan, skip, liveness, layer, ordering and ceiling checks. A run is unjudgeable when any test fails or errors (including strict unexpected passes), flags, TOML or trace JSON are invalid or unsupported, effective test-runner ignore filters hide tests outside ignore-tests, the test invocation narrows collection to a subset of tests, or the self-check traces zero source functions on executed tests."
    scope = [ref.component("core"), ref.component("cli"), ref.component("lang_crates")]
}

ael.Constraint("no_silent_bypasses") {
    title = "No silent bypasses"
    category = "policy"
    statement = "Every skip, deselection, empty target list or layer that differs from its declaration fails raison check, and an unexecuted behavior never reports as passed."
    description = "A full or partial skip (including collection-time skips and non-executing expected failures) needs allow-skip or a platforms list that excludes the OS recorded in the trace, whatever machine runs raison check. A deselected case needs deselected=true, which itself fails when no case was deselected. targets=[] needs no-target-reason and fails when the test reaches source functions. The declared layer must equal the observed one. An entry with zero executed cases reports not-verified and counts toward max-unverified-behaviors."
    scope = [ref.component("core"), ref.component("verifier"), ref.component("lang_crates")]
}

ael.Assumption("fresh_ci_trace") {
    title = "CI traces the reviewed commit"
    statement = "The CI workflow generates the trace file from the commit under review in the same run that checks it."
    description = "raison check validates the schema version, recorded errors and self-check of a trace, not where the file came from."
    if_broken = "A committed or stale trace file can pass raison check for tests that no longer match the code."
}

ael.Assumption("reviewed_policy_files") {
    title = "Owners review policy files"
    statement = "CODEOWNERS requires a human review of changes to behaviors.toml, raison.toml, conftest.py and .github/workflows/."
    if_broken = "An agent below the ceilings can invent distinct summaries, raise a ceiling in its own pull request or detach the tracer from CI unnoticed."
}
