import ael
import ael.impl
import ael.ref

# Module seams from ARCHITECTURE.md. A component for code that does not exist
# yet has no `owns`, because an empty glob fails the check. Its first file fails
# as `bind/unowned-file`: bind it here, to the path its `description` names.
# `forbids` checks imports only, not Cargo.toml, pyproject.toml or std paths.

_no_llm = ael.Forbid(ref.component("llm_sdk")) {per = [ref.constraint("no_llm")]}
_isolated = [ref.decision("cargo_crate_isolation")]
_pure = [ref.decision("pure_decision_modules")]

# Third-party dependencies. AEL matches exact package names, so list each one.

ael.Component("tree_sitter") {
    title = "Tree-sitter"
    statement = "Third-party parsers and grammars that only a language crate uses."
    external = True
}

ael.Component("static_analysis") {
    title = "Python static analysis"
    statement = "Python parsing modules that the runtime plugin leaves to its Rust crate."
    external = True
}

ael.Component("llm_sdk") {
    title = "LLM SDKs"
    statement = "Language model client libraries, which no part of raison imports."
    external = True
}

impl.Bind(ref.component("tree_sitter")) {
    packages = [
        "tree_sitter_go"
        "tree_sitter_javascript"
        "tree_sitter_language"
        "tree_sitter_python"
        "tree_sitter_rust"
        "tree_sitter_typescript"
    ]
}

impl.Bind(ref.component("static_analysis")) {packages = ["ast", "libcst", "tree_sitter", "tree_sitter_python"]}

impl.Bind(ref.component("llm_sdk")) {
    packages = [
        "anthropic"
        "async_openai"
        "cohere"
        "genai"
        "google.genai"
        "google.generativeai"
        "langchain"
        "langchain_rust"
        "litellm"
        "mistralai"
        "ollama"
        "ollama_rs"
        "openai"
        "rig"
    ]
}

# Core crate and its modules

ael.Component("core") {
    title = "Core"
    statement = "The language-agnostic crate that schedules breaks, decides verdicts and reports them."
    description = """\
crates/raison-core/, with zero tree-sitter or language-crate dependencies.
It owns only lib.rs; bind each new module to a child component.
"""
    satisfies = [ref.requirement("reason_for_each_test")]
    preserves = [ref.invariant("user_tree_never_mutated")]
    forbids = [
        ael.Forbid(ref.component("tree_sitter")) {per = _isolated}
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        ael.Forbid(ref.component("langs")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
        _no_llm
    ]
}

ael.Component("config") {
    title = "Configuration"
    statement = "Parses raison.toml, compares it with the base branch and reports onboarding notices."
    description = """\
crates/raison-core/src/config.rs. Owns raison.toml, the base-config diff and, with the CLI, the flags.
"""
    parent = ref.component("core")
}

ael.Component("repo") {
    title = "Repository access"
    statement = "Reads Git state and makes the isolated scratch copies that each worker changes."
    description = """\
crates/raison-core/src/repo.rs. Owns the merge-base, the changed and deleted files and the per-worker scratch directories.
"""
    parent = ref.component("core")
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Component("lang") {
    title = "Language interface"
    statement = "Defines the static Language interface and the break, test and notice types."
    description = "crates/raison-core/src/lang.rs"
    parent = ref.component("core")
}

ael.Component("runner") {
    title = "Execution seam"
    statement = "Defines TestRunner, WorkerSession and the protocol types that language runtimes speak."
    description = "crates/raison-core/src/runner.rs"
    parent = ref.component("core")
}

ael.Component("engine") {
    title = "Engine"
    statement = "Orchestrates check, trace and audit, and schedules the break search."
    description = """\
crates/raison-core/src/engine/mod.rs (check, trace and audit) and search.rs (break scheduler, witness reuse,
parallel fan-out, three-way confirmation). Owns the break queue, witness cache, confirmation state, time-limit and break_events.
"""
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
    description = """\
crates/raison-core/src/engine/verdicts.rs, including replay_verdicts().
"""
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
        ael.Forbid(ref.component("runner")) {per = _pure}
    ]
}

ael.Component("report") {
    title = "Report"
    statement = "Renders a report value as command-line text, without any I/O."
    description = """\
crates/raison-core/src/report.rs. Renders rollups, notices and the 5x speed hint.
"""
    parent = ref.component("core")
    forbids = [
        ael.Forbid(ref.component("repo")) {per = _pure}
        ael.Forbid(ref.component("runner")) {per = _pure}
    ]
}

impl.Bind(ref.component("core")) {owns = [impl.glob("crates/raison-core/src/lib.rs")]}

# The two seams

ael.Interface("language") {
    title = "Static language seam"
    statement = "Isolates grammars, break rewriting, test extraction, harness notices and scratch overlays behind one trait."
    mechanism = "plugin"
    description = """\
Trait raison_core::lang::Language, defined in crates/raison-core/src/lang.rs:
id(&self) -> &'static str
instrument_sources(&self, files: &[SourceFile]) -> Result<Vec<InstrumentedFile>, LangError>
extract_tests(&self, files: &[SourceFile]) -> Result<Vec<TestDef>, LangError>
harness_notices(&self, changed_files: &[ChangedFile]) -> Vec<Notice>
prepare_scratch_env(&self, repo_root: &Path, scratch_dir: &Path) -> Result<ScratchEnv, LangError>
"""
}

ael.Interface("test_runner") {
    title = "Execution seam"
    statement = "Isolates target-runtime execution behind a language-agnostic protocol."
    mechanism = "plugin"
    description = """\
Defined in crates/raison-core/src/runner.rs. TestRunner::validate_syntax, self_check, trace and spawn_worker;
WorkerSession::run(&mut self, request: &RunRequest) -> Result<RunResponse, RunnerError> and restart.
"""
}

# Language crates. Every language crate is a child of `lang_crates`, which
# forbids itself, so no child can import a sibling.

ael.Component("lang_crates") {
    title = "Language crates"
    statement = "Groups the self-contained crates that each add one target language."
    description = """\
Each language is one crate, crates/raison-lang-<language>/, depending only on raison-core and tree-sitter-<language>.
Adding one changes neither raison-core nor raison-cli:
1. Implement raison_core::lang::Language and raison_core::runner::TestRunner in the new crate.
2. Put any in-process test-runner hook and its manifest under its runtime/ directory.
3. Register the crate behind a lang-<language> feature in crates/raison-langs/.
4. Add its component to .ael/system.k with parent = ref.component("lang_crates"), which forbids sibling imports.
"""
    forbids = [
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        ael.Forbid(ref.component("langs")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
        _no_llm
    ]
}

ael.Component("lang_python") {
    title = "Python language crate"
    implements = [ref.interface("language"), ref.interface("test_runner")]
    statement = "Owns tree-sitter-python analysis, break rewriting, scratch environment setup and the Python adapter."
    description = """\
crates/raison-lang-python/. Planned layout: src/lib.rs registers PythonLanguage and PythonAdapter, breaks.rs finds break sites and
writes inline switches, tests_ast.rs extracts normalized test-function ASTs, env.rs prepares the read-only .venv
overlay and the conftest and pytest notices, and runner.rs spawns runtime/raison over JSON lines.
"""
    parent = ref.component("lang_crates")
    preserves = [ref.invariant("user_tree_never_mutated")]
}

ael.Component("python_runtime") {
    title = "Python runtime plugin"
    statement = "Runs inside the target interpreter: runtime hooks, syntax validation and protocol handling only."
    description = """\
crates/raison-lang-python/runtime/raison/. Planned layout: _runtime.py holds the _rz(id) switch, the reach logger and cache clearing,
plugin.py the pytest plugin (trace and persistent worker modes, collecting callspec.params), protocol.py the IPC models matching
raison_core::runner, and validate.py the compile() check. No scheduling, verdict logic or static test diffing.
"""
    parent = ref.component("lang_python")
    runtime = "pytest_plugin"
    forbids = [ael.Forbid(ref.component("static_analysis")) {per = [ref.decision("thin_runtime")]}]
}

impl.Bind(ref.component("lang_python")) {owns = [impl.glob("crates/raison-lang-python/**")]}
impl.Bind(ref.component("python_runtime")) {owns = [impl.glob("crates/raison-lang-python/runtime/**")]}

# Catalog and binary

ael.Component("langs") {
    title = "Language catalog"
    statement = "Registers the language crates that Cargo features enable."
    description = """\
crates/raison-langs/. It depends only on raison-core and feature-gated language crates. builtin_languages() wires the registry, and the default Cargo feature is lang-python.
"""
    forbids = [
        ael.Forbid(ref.component("tree_sitter")) {per = _isolated}
        ael.Forbid(ref.component("cli")) {per = _isolated}
        _no_llm
    ]
}

ael.Component("cli") {
    title = "Command line"
    statement = "Parses arguments, maps errors to exit codes and calls the core."
    description = """\
crates/raison-cli/, the raison binary. It depends only on raison-core and raison-langs and maps errors to exit 0, 1 or 2.
"""
    forbids = [
        ael.Forbid(ref.component("tree_sitter")) {per = _isolated}
        ael.Forbid(ref.component("lang_crates")) {per = _isolated}
        _no_llm
    ]
}
