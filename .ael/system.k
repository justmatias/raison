import ael
import ael.impl
import ael.ref

# A component for code that does not exist yet has no `owns`, because an empty
# glob fails the check. Its first file fails as `bind/unowned-file`: bind it here.

_isolated = [ref.decision("cargo_crate_isolation")]
_pure = [ref.decision("pure_decision_modules")]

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
    statement = "Parses raison.toml and [ceilings], merges base ceilings under --base-config and reports config notices, without any I/O."
    description = "crates/raison-core/src/config.rs"
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
    ]
}

ael.Component("registry") {
    title = "Behavior registry"
    statement = "Parses behaviors.toml, sorts entries into canonical order and scaffolds entries for init, without any I/O."
    description = "crates/raison-core/src/registry.rs"
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
    ]
}

ael.Component("repo") {
    title = "Repository access"
    statement = "Reads Git merge-base config, base registry and changed paths (including workflow notices), normalizes repository-relative POSIX paths, reads trace files, and writes only raison.toml or behaviors.toml for init and fmt."
    description = "crates/raison-core/src/repo.rs"
    parent = ref.component("core")
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Component("lang") {
    title = "Language interface"
    statement = "Defines the language seam and shared line-count, harness-notice and behavior-naming types."
    description = "crates/raison-core/src/lang.rs"
    parent = ref.component("core")
}

ael.Component("trace") {
    title = "Trace protocol"
    statement = "Defines and parses the versioned trace JSON protocol emitted by language tracer plugins, without any I/O."
    description = "crates/raison-core/src/trace.rs"
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
    ]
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
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
    ]
}

ael.Component("verifier") {
    title = "Verifier"
    statement = "Runs all deterministic binding, orphan, skip, liveness, layer, ordering and ceiling checks with base exemptions as a pure function."
    description = "crates/raison-core/src/engine/verify.rs"
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
    ]
}

ael.Component("report") {
    title = "Report"
    statement = "Renders check violations, behavior diffs, notices and trace summaries as command-line text, without any I/O."
    description = "crates/raison-core/src/report.rs"
    parent = ref.component("core")
    satisfies = [ref.requirement("actionable_report")]
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
    ]
}

# Every language crate is a child of `lang_crates`, which forbids itself, so no
# child can import a sibling.

ael.Component("lang_crates") {
    title = "Language crates"
    statement = "Groups the self-contained crates that each add one target language."
    forbids = [
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        ael.Forbid(ref.component("langs")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
    ]
}

ael.Component("lang_python") {
    title = "Python language crate"
    statement = "Supplies .py physical line counting, pytest harness notices (conftest.py and pyproject.toml) and pytest node-ID behavior naming, and houses the pytest runtime plugin."
    description = "crates/raison-lang-python/"
    parent = ref.component("lang_crates")
    implements = [ref.interface("language")]
    uses = [ref.component("core")]
}

ael.Component("python_runtime") {
    title = "Python runtime plugin"
    statement = "Runs as a pytest11 plugin (--raison-trace=<file>) inside Python 3.12+ pytest to trace in-function execution, attribute fixture CLI launches, collect pre-deselection tests, enforce ignore/narrowing guards, shim child processes and write one merged versioned trace JSON file."
    description = "crates/raison-lang-python/runtime/; reads tracing config keys from raison.toml via tomllib and uses sys.monitoring, FixtureRequest.getfixturevalue hooks, Popen hooking, sitecustomize.py and xdist shard merging."
    parent = ref.component("lang_python")
    runtime = "pytest_plugin"
    implements = [ref.interface("trace_format")]
    preserves = [ref.invariant("user_tree_never_mutated"), ref.invariant("deterministic_attribution")]
    forbids = [
        ael.Forbid(ref.component("python_ast")) {per = [ref.decision("thin_runtime")]}
    ]
}

impl.Bind(ref.component("lang_python")) {owns = [impl.glob("crates/raison-lang-python/**")]}
impl.Bind(ref.component("python_runtime")) {owns = [impl.glob("crates/raison-lang-python/runtime/**")]}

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
    uses = [ref.component("core"), ref.component("langs")]
    forbids = [
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
    ]
}

ael.Component("python_ast") {
    title = "Python syntax trees"
    statement = "Parses Python source into syntax trees from the standard library."
    external = True
}

impl.Bind(ref.component("python_ast")) {packages = ["ast"]}
