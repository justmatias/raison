import ael
import ael.ref

ael.Requirement("reason_for_each_test") {
    title = "A verified behavior for each test"
    statement = "Every collected test binds to a trace-verified behavior in behaviors.toml under layer rules and repo-wide ceilings."
}

ael.Requirement("actionable_report") {
    title = "Act on the report"
    statement = "Every violation names the test, behavior, target, layer or ceiling that failed and what action clears it."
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
    statement = "raison check exits 0 when checks pass, 1 on registry, layer, ordering or ceiling violations, and 2 on failing tests or invalid runs."
    scope = [ref.component("core"), ref.component("cli")]
}

ael.Assumption("python_312_monitoring") {
    title = "Python 3.12+ monitoring suffices"
    statement = "Target Python projects run Python 3.12 or newer so sys.monitoring can trace in-function source execution."
    if_broken = "Python 3.11 or older cannot load sys.monitoring, requiring a sys.settrace fallback in python_runtime."
}
