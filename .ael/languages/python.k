import ael
import ael.impl
import ael.ref

ael.Component("lang_python") {
    title = "Python language crate"
    statement = "Implements the language seam for Python and pytest, and houses the pytest runtime plugin."
    description = "crates/raison-lang-python/; treats __init__.py as an index file, reports harness notices for conftest.py and pyproject.toml, and parses pytest node IDs (file.py::fn or file.py::TestClass::fn) to name behaviors."
    parent = ref.component("lang_crates")
    implements = [ref.interface("language")]
    uses = [ref.component("core")]
}

ael.Component("python_runtime") {
    title = "Python runtime plugin"
    statement = "Traces a pytest run on Python 3.12+ from inside the process and writes one merged, versioned trace JSON file."
    description = "crates/raison-lang-python/runtime/; a pytest11 plugin that reads tracing config keys from .raison/raison.toml via tomllib and uses sys.monitoring, FixtureRequest.getfixturevalue hooks, Popen hooking, sitecustomize.py and xdist shard merging."
    parent = ref.component("lang_python")
    runtime = "pytest_plugin"
    implements = [ref.interface("trace_format")]
    consumes = [ref.interface("config_format")]
    preserves = [
        ref.invariant("user_tree_never_mutated"), ref.invariant("in_function_liveness")
        ref.invariant("observed_layers"), ref.invariant("deterministic_attribution")
    ]
    forbids = [
        ael.Forbid(ref.component("python_ast")) {per = [ref.decision("thin_runtime")]}
    ]
}

impl.Bind(ref.component("lang_python")) {owns = [impl.glob("crates/raison-lang-python/**")]}
impl.Bind(ref.component("python_runtime")) {owns = [impl.glob("crates/raison-lang-python/runtime/**")]}

ael.Component("python_ast") {
    title = "Python syntax trees"
    statement = "Parses Python source into syntax trees from the standard library."
    external = True
}

impl.Bind(ref.component("python_ast")) {packages = ["ast"]}

ael.Operation(ref.component("python_runtime"), "record_trace") {
    title = "Record a pytest run"
    statement = "Records a pytest session started with --raison-trace=<file> and writes one complete trace file when it ends."
    description = "xdist workers write temporary shards. The controller merges them in sorted order, moves the result into place with an atomic rename and removes the shards. At session start the plugin, or the controller under xdist, removes any file already at the trace path, so an aborted run leaves no earlier trace behind. Without the flag the plugin does nothing."
    interface = ref.interface("trace_format")
    effects = ["io"]
    errors = {
        rejected_collection = "An ignore filter outside ignore-tests or a narrowed invocation is recorded in the trace, so raison check exits 2."
        invalid_config = "A raison.toml that exists but is invalid stops the pytest run with an error, and the plugin never falls back to defaults."
    }
    preserves = [
        ref.invariant("user_tree_never_mutated"), ref.invariant("in_function_liveness")
        ref.invariant("observed_layers"), ref.invariant("deterministic_attribution")
    ]
}

ael.Assumption("python_312_monitoring") {
    title = "Python 3.12+ monitoring suffices"
    statement = "Target Python projects run Python 3.12 or newer so sys.monitoring can trace in-function source execution."
    if_broken = "Python 3.11 or older cannot load sys.monitoring, requiring a sys.settrace fallback in python_runtime."
}

ael.Decision("runtime_monitoring_tracing") {
    title = "Trace Python with sys.monitoring"
    statement = "The pytest11 plugin traces in-function execution with sys.monitoring and follows child Python processes through a sitecustomize.py shim."
    description = "The plugin activates on --raison-trace=<file> and injects the shim in pytest_configure. It clears cache_clear() caches for each test, keeps only the final attempt of a rerun, and merges xdist worker shards with deterministic sorting into one trace JSON file."
    rationale = "In-function tracing avoids import-order noise across xdist workers, and controller-side merging yields one self-contained trace artifact."
    governs = [ref.component("python_runtime")]
    motivated_by = [ref.invariant("user_tree_never_mutated"), ref.invariant("in_function_liveness"), ref.invariant("deterministic_attribution")]
    assumes = [ref.assumption("python_312_monitoring")]
    rejected_alternatives = {
        source_rewriting_scratch_pool = "Rewriting source files in scratch copies added complexity for break switching that Option C does not use."
    }
}

ael.Decision("single_pass_collection") {
    title = "Collect tests during the traced run"
    statement = "The plugin records collected, deselected and collection-skipped tests through hooks in the traced run itself."
    description = "It hooks pytest_collection_modifyitems, pytest_deselected and pytest_collectreport, and records xfail(run=False) as skipped. It flags narrowed test invocations and effective ignore options (CLI flags, addopts, PYTEST_ADDOPTS or conftest.py collect_ignore/collect_ignore_glob) outside ignore-tests."
    rationale = "Single-pass collection sees the filters that addopts and PYTEST_ADDOPTS apply to the run being judged."
    governs = [ref.component("python_runtime")]
    motivated_by = [ref.constraint("no_silent_bypasses"), ref.constraint("blocking_check")]
    rejected_alternatives = {
        separate_collect_only_pass = "Running pytest --collect-only -q missed -m/-k and --ignore filters configured in addopts."
    }
}

ael.Decision("fixture_dependency_layers") {
    title = "Attribute launches through fixture dependencies"
    statement = "The plugin attributes a project CLI launch inside a fixture to every test that depends on that fixture."
    description = "It tracks active fixture stacks plus FixtureRequest.getfixturevalue dependencies. A launch is detected when the child shim sees a child Python process run a function under source, or when the Popen hook matches cli-commands against the executable basename or python -m."
    rationale = "Fixture-dependency tracking makes setup CLI attribution deterministic, whichever test or worker first sets the fixture up."
    governs = [ref.component("python_runtime")]
    motivated_by = [ref.invariant("observed_layers"), ref.invariant("deterministic_attribution")]
}
