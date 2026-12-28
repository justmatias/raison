# AEL specification for raison

This specification models raison's Cargo workspace and Python runtime, and `ael check` verifies the code against it.

- `intent.k`: language-agnostic requirements and constraints.
- `system.k`: top-level components, ownership globs and dependency boundaries.
- `reasoning.k`: language-agnostic architectural decisions and rejected alternatives.
- `core/core.k`: the `language` and `trace_format` interfaces, safety/consistency invariants (`user_tree_never_mutated`, `deterministic_attribution`) and proof bindings.
- `languages/python.k`: the first target language (`lang_python`, `python_runtime`), Python 3.12+ monitoring assumption and pytest tracing decision. Additional languages add a sibling file (e.g. `.ael/languages/<lang>.k`) without changing `intent.k`, `core/core.k` or `reasoning.k`.

## Known unmodeled obligations & tracing limits

`ael check` does not inspect these, so code review and tests cover them:

1. **Manifest dependencies (every crate):** one declared in `Cargo.toml` but not imported. `deptry` checks the Python runtime's `pyproject.toml`.
2. **Hidden imports (every crate):** under `#[cfg(test)]`, through `extern crate` or `importlib`, or of a third-party package under `TYPE_CHECKING`.
3. **Model calls (`constraint.no_llm`):** no LLM SDK or HTTP call is checked.
4. **Standard-library I/O (`component.config`, `component.trace`, `component.registry`, `component.diff`, `component.verifier`, `component.report`):** `std::fs` and `std::process`.
5. **Runtime logic (`component.python_runtime`):** `behaviors.toml` parsing, formatting, verification or ceiling checks written inside the plugin (only tracing config keys from `raison.toml` are read).
6. **Python runtime tests:** the spec does not index them, so none of their imports are checked.
7. **Subprocess & child-tracing blind spots (`invariant.deterministic_attribution`):** `os.system`, `os.posix_spawn`, `os.exec*`, `multiprocessing` children, children launched with `python -I`/`-E`, a different Python version, a pre-existing `sitecustomize.py`, or a `SIGKILL` before `atexit` bypass the `Popen` hook or child shim; plain module-level dict caches without `cache_clear()` are not cleared between tests.
8. **Base `allow-skip` transition limit (`decision.base_ceilings_only`):** a `base` entry that already carried `allow-skip` and executed on `base`, but that the PR causes to skip unconditionally, still counts as unverified in `base` because `base` code is not executed.
9. **Trace provenance (`decision.decoupled_trace_file`):** `raison check --trace <file>` validates schema version, recorded test/collection errors and the self-check, but relies on CI workflow ownership (`CODEOWNERS` on `.github/workflows/`) so the trace file is generated fresh during the workflow rather than committed or replaced with a stale file.
