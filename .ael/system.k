import ael
import ael.impl
import ael.ref

# A component for code that does not exist yet has no `owns`, because an empty
# glob fails the check. Its first file fails as `bind/unowned-file`: bind it here.

_isolated = [ref.decision("cargo_crate_isolation")]
_pure = [ref.decision("pure_decision_modules")]

ael.Component("core") {
    title = "Core"
    statement = "Schedules breaks, decides verdicts and reports them without knowing any target language."
    description = "crates/raison-core/"
    satisfies = [ref.requirement("reason_for_each_test")]
    preserves = [ref.invariant("user_tree_never_mutated")]
    consumes = [ref.interface("language"), ref.interface("test_runner")]
    forbids = [
        ael.Forbid(ref.component("tree_sitter")) {per = _isolated}
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        ael.Forbid(ref.component("langs")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
    ]
}

impl.Bind(ref.component("core")) {owns = [impl.glob("crates/raison-core/src/lib.rs")]}

ael.Component("config") {
    title = "Configuration"
    statement = "Parses raison.toml, compares it with the base branch and reports onboarding notices."
    description = "crates/raison-core/src/config.rs"
    parent = ref.component("core")
}

ael.Component("repo") {
    title = "Repository access"
    statement = "Reads Git state and makes the isolated scratch copies that each worker changes."
    description = "crates/raison-core/src/repo.rs"
    parent = ref.component("core")
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Component("lang") {
    title = "Language interface"
    statement = "Defines the static language seam and the break, test and notice types."
    description = "crates/raison-core/src/lang.rs"
    parent = ref.component("core")
}

ael.Component("runner") {
    title = "Execution seam"
    statement = "Defines the execution seam and the protocol types that language runtimes speak."
    description = "crates/raison-core/src/runner.rs"
    parent = ref.component("core")
}

ael.Component("engine") {
    title = "Engine"
    statement = "Orchestrates check, trace and audit, and schedules the break search."
    description = "crates/raison-core/src/engine/mod.rs and search.rs"
    parent = ref.component("core")
}

ael.Component("diff") {
    title = "Test diff"
    statement = "Compares base and head tests to find the new ones, without any I/O."
    description = "crates/raison-core/src/engine/diff.rs"
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
        ael.Forbid(ref.component("runner")) {per = _pure}
    ]
}

ael.Component("verdicts") {
    title = "Verdicts"
    statement = "Resolves verdicts from recorded break results as a pure deterministic function."
    description = "crates/raison-core/src/engine/verdicts.rs"
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
        ael.Forbid(ref.component("runner")) {per = _pure}
    ]
}

ael.Component("report") {
    title = "Report"
    statement = "Renders a report value as command-line text, without any I/O."
    description = "crates/raison-core/src/report.rs"
    parent = ref.component("core")
    satisfies = [ref.requirement("actionable_report")]
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
        ael.Forbid(ref.component("runner")) {per = _pure}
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
    statement = "Finds and rewrites Python break sites, extracts tests and drives the runtime plugin."
    description = "crates/raison-lang-python/"
    parent = ref.component("lang_crates")
    implements = [ref.interface("language"), ref.interface("test_runner")]
    preserves = [ref.invariant("user_tree_never_mutated")]
    uses = [ref.component("core"), ref.component("tree_sitter")]
}

ael.Component("python_runtime") {
    title = "Python runtime plugin"
    statement = "Runs inside the target interpreter to trace tests, switch breaks and validate rewritten files."
    description = "crates/raison-lang-python/runtime/"
    parent = ref.component("lang_python")
    runtime = "pytest_plugin"
    forbids = [
        ael.Forbid(ref.component("tree_sitter")) {per = [ref.decision("thin_runtime")]}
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
        ael.Forbid(ref.component("tree_sitter")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
    ]
}

ael.Component("cli") {
    title = "Command line"
    statement = "Parses arguments, maps errors to exit codes and calls the core."
    description = "crates/raison-cli/"
    uses = [ref.component("core"), ref.component("langs")]
    forbids = [
        ael.Forbid(ref.component("tree_sitter")) {per = _isolated}
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
    ]
}

# External dependencies

ael.Component("tree_sitter") {
    title = "Tree-sitter parsers"
    statement = "Parses target-language source into syntax trees for a language crate."
    external = True
}

impl.Bind(ref.component("tree_sitter")) {packages = ["tree_sitter", "tree_sitter_python"]}

ael.Component("python_ast") {
    title = "Python syntax trees"
    statement = "Parses Python source into syntax trees from the standard library."
    external = True
}

impl.Bind(ref.component("python_ast")) {packages = ["ast"]}
