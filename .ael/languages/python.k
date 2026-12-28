import ael
import ael.impl
import ael.ref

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

ael.Component("python_ast") {
    title = "Python syntax trees"
    statement = "Parses Python source into syntax trees from the standard library."
    external = True
}

impl.Bind(ref.component("python_ast")) {packages = ["ast"]}

ael.Assumption("python_312_monitoring") {
    title = "Python 3.12+ monitoring suffices"
    statement = "Target Python projects run Python 3.12 or newer so sys.monitoring can trace in-function source execution."
    if_broken = "Python 3.11 or older cannot load sys.monitoring, requiring a sys.settrace fallback in python_runtime."
}

ael.Decision("runtime_monitoring_tracing") {
    title = "Trace Python with sys.monitoring and single-pass collection"
    statement = "The Python pytest11 plugin activates on --raison-trace=<file>, traces in-function execution via Python 3.12+ sys.monitoring (with per-test cache_clear() unless clear-caches=false) and child sitecustomize.py shims injected in pytest_configure (with Popen hooking plus cli-commands basename and python -m fallback), hooks pytest_collection_modifyitems, pytest_deselected and pytest_collectreport in the same run (recording xfail(run=False) as skipped), flags effective ignore options (CLI flags, addopts, PYTEST_ADDOPTS or conftest.py collect_ignore/collect_ignore_glob) outside ignore-tests and narrowed test invocations, tracks active fixture stacks plus FixtureRequest.getfixturevalue dependencies, retains only final attempts on reruns, and merges xdist worker shards with deterministic sorting into one trace JSON file."
    rationale = "Single-pass collection sees addopts/PYTEST_ADDOPTS filters, in-function tracing avoids import-order noise across xdist workers, fixture-dependency tracking makes setup CLI attribution deterministic, and controller-side merging yields one self-contained trace artifact."
    governs = [ref.component("python_runtime")]
    motivated_by = [ref.invariant("user_tree_never_mutated"), ref.invariant("deterministic_attribution"), ref.constraint("no_silent_bypasses")]
    assumes = [ref.assumption("python_312_monitoring")]
    rejected_alternatives = {
        source_rewriting_scratch_pool = "Rewriting source files in scratch copies added complexity for break switching that Option C does not use."
        separate_collect_only_pass = "Running pytest --collect-only -q missed -m/-k and --ignore filters configured in addopts."
    }
}
