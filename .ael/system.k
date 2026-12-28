import ael
import ael.impl
import ael.ref

# A component for code that does not exist yet has no `owns`, because an empty
# glob fails the check. Its first file fails as `bind/unowned-file`: bind it here.

_isolated = [ref.decision("cargo_crate_isolation")]
_pure = [ref.decision("pure_decision_modules")]

# `repo` does the I/O and `engine` calls it, so a pure module imports neither.
_pure_boundaries = [
    ael.Forbid(ref.component("repo")) {per = _pure}
    ael.Forbid(ref.component("engine")) {per = _pure}
]

ael.Component("core") {
    title = "Core"
    statement = "Verifies, scaffolds, formats and reports the behavior registry without knowing any target language."
    description = "crates/raison-core/"
    satisfies = [ref.requirement("reason_for_each_test")]
    preserves = [ref.invariant("user_tree_never_mutated")]
    consumes = [ref.interface("language"), ref.interface("trace_format")]
    forbids = [
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        ael.Forbid(ref.component("langs")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
    ]
}

impl.Bind(ref.component("core")) {owns = [impl.glob("crates/raison-core/src/lib.rs")]}

ael.Component("config") {
    title = "Configuration"
    statement = "Parses raison.toml, merges base ceilings, renders the initial file for init and reports config notices, without any I/O."
    description = "crates/raison-core/src/config.rs"
    parent = ref.component("core")
    implements = [ref.interface("config_format")]
    forbids = _pure_boundaries
}

ael.Component("registry") {
    title = "Behavior registry"
    statement = "Parses behaviors.toml, sorts entries into canonical order and scaffolds entries for init, without any I/O."
    description = "crates/raison-core/src/registry.rs"
    parent = ref.component("core")
    implements = [ref.interface("registry_format")]
    forbids = _pure_boundaries
}

ael.Component("repo") {
    title = "Repository access"
    statement = "Performs all of the core's Git and file access, and writes only raison's own files in .raison/."
    description = "crates/raison-core/src/repo.rs; reads trace files, merge-base config, the base registry and changed paths (including workflow notices)."
    parent = ref.component("core")
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Component("paths") {
    title = "Repository paths"
    statement = "Normalizes and validates repository-relative POSIX paths, without any I/O."
    description = "crates/raison-core/src/paths.rs"
    parent = ref.component("core")
    forbids = _pure_boundaries
}

ael.Component("lang") {
    title = "Language interface"
    statement = "Defines the language seam and its shared index-file, harness-notice, test-ID and behavior-naming types."
    description = "crates/raison-core/src/lang.rs"
    parent = ref.component("core")
    forbids = _pure_boundaries
}

ael.Component("trace") {
    title = "Trace protocol"
    statement = "Defines and parses the versioned trace JSON protocol emitted by language tracer plugins, without any I/O."
    description = "crates/raison-core/src/trace.rs"
    parent = ref.component("core")
    forbids = _pure_boundaries
}

ael.Component("engine") {
    title = "Engine"
    statement = "Orchestrates init, fmt, trace and check across repository state, parsed trace JSON, verification and reporting."
    description = "crates/raison-core/src/engine/mod.rs"
    parent = ref.component("core")
}

ael.Component("diff") {
    title = "Registry diff"
    statement = "Compares base and head behaviors.toml entries to compute behavior diffs, without any I/O."
    description = "crates/raison-core/src/engine/diff.rs"
    parent = ref.component("core")
    forbids = _pure_boundaries
}

ael.Component("verifier") {
    title = "Verifier"
    statement = "Runs all deterministic binding, orphan, skip, liveness, layer, ordering and ceiling checks with base exemptions as a pure function."
    description = "crates/raison-core/src/engine/verify.rs"
    parent = ref.component("core")
    satisfies = [ref.requirement("bounded_suite")]
    forbids = _pure_boundaries
}

ael.Component("report") {
    title = "Report"
    statement = "Renders check violations, behavior diffs, notices and trace summaries as command-line text, without any I/O."
    description = "crates/raison-core/src/report.rs"
    parent = ref.component("core")
    satisfies = [ref.requirement("actionable_report")]
    forbids = _pure_boundaries
}

# Every language crate is a child of `lang_crates`, which forbids itself, so no
# child can import a sibling. Language-specific components live under `.ael/languages/`.

ael.Component("lang_crates") {
    title = "Language crates"
    statement = "Groups the self-contained crates that each add one target language."
    satisfies = [ref.requirement("pluggable_languages")]
    forbids = [
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        ael.Forbid(ref.component("langs")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
    ]
}

ael.Component("langs") {
    title = "Language catalog"
    statement = "Registers the language crates that Cargo features enable."
    description = "crates/raison-langs/"
    uses = [ref.component("core"), ref.component("lang_python")]
    forbids = [
        ael.Forbid(ref.component("cli")) {per = _isolated}
    ]
}

ael.Component("cli") {
    title = "Command line"
    statement = "Parses arguments for init, fmt, trace and check, maps outcomes to exit codes 0, 1 and 2, and calls the core."
    description = "crates/raison-cli/"
    implements = [ref.interface("command_line")]
    uses = [ref.component("core"), ref.component("langs")]
    forbids = [
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
    ]
}
