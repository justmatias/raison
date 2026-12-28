import ael
import ael.ref

ael.Requirement("reason_for_each_test") {
    title = "A verified behavior for each test"
    statement = "Every pre-deselection test function binds 1-to-1 to a behavior in behaviors.toml, every behavior binds to a collected or collection-skipped test and targets that exist under source, and raison check verifies bindings, orphans, case counts and summaries, skips, target liveness, exact layer, canonical order and repo-wide ceilings."
}

ael.Requirement("actionable_report") {
    title = "Act on the report"
    statement = "raison check emits strictly binary pass/fail verdicts (no line-overlap hints), naming each failing test, behavior, target, layer or ceiling and what action clears it, alongside not-verified counts, behavior diffs and harness/config/workflow notices."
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
    statement = "raison check exits 0 when every check passes, 1 on binding, orphan, skip, liveness, layer, ordering or ceiling violations, and 2 with no registry verdicts when any test fails or errors (including strict xpass), flags, TOML or trace JSON are invalid or unsupported, effective runner ignore filters (such as CLI flags, addopts, PYTEST_ADDOPTS or conftest.py collect_ignore/collect_ignore_glob) hide tests outside ignore-tests, the test invocation narrows collection to a subset of tests, or the self-check traces zero source functions on executed tests."
    scope = [ref.component("core"), ref.component("cli"), ref.component("python_runtime")]
}

ael.Constraint("no_silent_bypasses") {
    title = "No silent skip, deselection or layer bypasses"
    category = "policy"
    statement = "Any full or partial skip (including collection-time skips and xfail(run=False)) without allow-skip or a platforms list excluding the current OS, any deselected case without deselected=true (or deselected=true with zero deselected cases), targets=[] without no-target-reason (or reaching source functions), and any mismatch between declared and observed layer all fail raison check; every entry with zero executed cases counts toward max-unverified-behaviors and reports not-verified, never passed."
    scope = [ref.component("core"), ref.component("verifier"), ref.component("python_runtime")]
}

ael.Assumption("python_312_monitoring") {
    title = "Python 3.12+ monitoring suffices"
    statement = "Target Python projects run Python 3.12 or newer so sys.monitoring can trace in-function source execution."
    if_broken = "Python 3.11 or older cannot load sys.monitoring, requiring a sys.settrace fallback in python_runtime."
}
