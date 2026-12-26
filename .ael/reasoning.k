import ael
import ael.ref

ael.Decision("cargo_crate_isolation") {
    title = "Isolate languages in crates"
    statement = "The core, each language, the catalog and the binary are separate Cargo crates."
    rationale = "A new language then needs no change to the core or the binary."
    governs = [ref.component("core"), ref.component("lang_crates"), ref.component("langs"), ref.component("cli")]
}

ael.Decision("thin_runtime") {
    title = "Keep the runtime plugin thin"
    statement = "A language's runtime plugin holds only runtime hooks, syntax validation and protocol handling."
    rationale = "Static analysis, scheduling and verdicts then have one owner in Rust."
    governs = [ref.component("python_runtime")]
}

ael.Decision("pure_decision_modules") {
    title = "Keep decisions pure"
    statement = "Test diffing, verdicts and report rendering take values and do no I/O."
    rationale = "Tests and replay_verdicts() can then run them without Git, Python or the clock."
    governs = [ref.component("diff"), ref.component("verdicts"), ref.component("report")]
}

ael.Decision("inline_break_switching") {
    title = "Switch breaks inline"
    statement = "Each source file is written once with every break built in, switched by ID at run time."
    description = "Proposed in docs/spec.md until Step 3 shows it works."
    rationale = "A worker stays warm and switching costs no reload."
    governs = [ref.component("lang_python"), ref.component("python_runtime")]
    rejected_alternatives = {
        module_reload = "Purged modules leave `from x import y` references and caches running healthy code, which hides breaks and costs a reload each."
    }
}
