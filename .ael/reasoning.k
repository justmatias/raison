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

ael.Decision("deep_modules") {
    title = "Prefer deep modules"
    statement = "Each module keeps a small interface over a deep implementation."
    rationale = "Callers and tests exercise rich behavior without learning internals."
    governs = [ref.component("core"), ref.component("lang_python")]
}

ael.Decision("single_state_owner") {
    title = "One owner per state"
    statement = "Each piece of state has exactly one owning crate and module."
    rationale = "A reader can then find where a value comes from and what can change it."
    governs = [ref.component(name) for name in ["config", "repo", "engine", "lang_python", "verdicts", "report", "cli"]]
}

ael.Decision("two_runner_adapters") {
    title = "Two runner adapters"
    statement = "The execution seam has a Python adapter and an in-memory FakeRunner from day one."
    rationale = "Search, witness reuse, timeouts and confirmation then run deterministically without Python."
    governs = [ref.component("runner"), ref.component("engine")]
}

ael.Decision("manifests_in_language_crates") {
    title = "Manifests stay with languages"
    statement = "A target language's runtime manifest and lockfile live in its crate, never at the repository root."
    rationale = "The root then holds only the Cargo workspace and repo-wide tooling: mise.toml, .pre-commit-config.yaml, .rulepack.toml and rulepack.lock."
    governs = [ref.component("lang_crates")]
}
