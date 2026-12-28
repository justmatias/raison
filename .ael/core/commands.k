import ael
import ael.ref

ael.Interface("command_line") {
    title = "raison commands"
    mechanism = "api"
    statement = "Developers, hooks and CI run init, fmt, trace and check, and read the text output and exit status."
    description = "Zero means success, one means check violations and two means that raison refused the request or could not judge the run."
}

ael.Operation(ref.component("engine"), "init") {
    title = "Scaffold a registry"
    statement = "Writes .raison/raison.toml and a canonically ordered .raison/behaviors.toml from a trace file."
    description = "It writes the tracing settings recorded in the trace into raison.toml, so check reads the same paths and CLI commands as the run. It also writes .raison/.gitignore with a traces/ entry, so traces stay out of Git while the other two files are committed. It validates the trace and renders every file before the first write, and moves each file into place atomically."
    interface = ref.interface("command_line")
    effects = ["io"]
    post = ["raison check on the same trace passes."]
    errors = {
        existing_files = "Exits 2 without overwriting raison.toml or behaviors.toml. Pass --force to replace them."
        unjudgeable_trace = "Exits 2 on an invalid trace, a failing suite, a recorded collection error or a failed self-check, and writes nothing."
        write_failure = "A disk error or a killed process can leave only some of the files written. Inspect .raison/ and rerun with --force."
    }
    satisfies = [ref.requirement("adopt_existing_suite")]
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Operation(ref.component("engine"), "fmt") {
    title = "Format the registry"
    statement = "Rewrites behaviors.toml in canonical order."
    interface = ref.interface("command_line")
    effects = ["io"]
    post = ["A second run changes nothing.", "An interrupted run leaves behaviors.toml either unchanged or fully formatted."]
    errors = {invalid_registry = "Exits 2 on a missing or invalid behaviors.toml and writes nothing."}
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Operation(ref.component("engine"), "trace") {
    title = "Inspect a trace"
    statement = "Prints each test's traced targets, layer, outcomes and runtime from a trace file."
    interface = ref.interface("command_line")
    effects = ["io"]
    errors = {unjudgeable_trace = "Exits 2 on an invalid trace, a failing suite, a recorded collection error or a failed self-check."}
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Operation(ref.component("engine"), "check") {
    title = "Check the registry"
    statement = "Verifies the registry against a trace file and the ceilings, then reports every violation in one run."
    interface = ref.interface("command_line")
    description = "--base <ref> adds behavior diffs, notices and ceiling exemptions against the merge-base. --base-config also reads the ceilings from there. A base file that cannot be read never makes the run unjudgeable."
    effects = ["io"]
    errors = {
        violations = "Exits 1. The report names what clears each violation."
        unjudgeable_run = "Exits 2 with no registry verdicts. Fix the suite, the flags or the files, then trace again."
        base_config_without_base = "Exits 2, because no merge-base can supply the ceilings."
        unresolved_base = "Exits 2 when --base <ref> has no merge-base with HEAD, as in a shallow clone, instead of checking without it."
    }
    satisfies = [ref.requirement("reason_for_each_test"), ref.requirement("bounded_suite"), ref.requirement("actionable_report")]
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Flow("trace_and_check") {
    title = "Trace once, then check"
    mode = "pipeline"
    trigger = "CI or a pre-push hook runs the project's own test command with the tracer plugin attached."
    statement = "One run of the existing test suite supplies all the evidence that raison check needs."
    steps = [
        ael.Step(ref.component("lang_crates")) {action = "The tracer plugin records the test run and writes one trace file."}
        ael.Step(ref.component("engine").operation("check")) {action = "Judge the registry from that file without running any test."}
    ]
    satisfies = [ref.requirement("reason_for_each_test"), ref.requirement("bounded_suite")]
}

ael.Flow("onboarding") {
    title = "Adopt an existing suite"
    mode = "pipeline"
    trigger = "A maintainer traces a passing suite that has no registry."
    statement = "A repository moves from an unregistered suite to a passing check with one trace file."
    steps = [
        ael.Step(ref.component("lang_crates")) {action = "Trace the suite with default settings or command-line overrides, because raison.toml does not exist yet."}
        ael.Step(ref.component("engine").operation("init")) {action = "Scaffold both files with ceilings at the observed counts."}
        ael.Step(ref.component("engine").operation("check")) {action = "Confirm that the scaffolded registry passes."}
    ]
    satisfies = [ref.requirement("adopt_existing_suite")]
}
