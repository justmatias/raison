# AEL specification for raison

This specification models raison's Cargo workspace and Python runtime, and `ael check` verifies the code against it. Read it with:

```bash
mise exec -- ael map                                 # components, boundaries and invariants
mise exec -- ael inspect --kind decision             # why the design is this way
mise exec -- ael inspect interface.trace_format      # one seam; also interface.language and interface.command_line
mise exec -- ael inspect flow.trace_and_check        # how one traced test run becomes a verdict
mise exec -- ael inspect component.lang_crates       # one component and the rules it must obey
```

Today the repository holds only the empty `raison-core` crate and the empty Python `raison` package. The spec declares the other components ahead of their code, which arrives with GitHub issues `#27`–`#38`.

## Files


- `intent.k`: language-agnostic requirements, constraints and the trust assumptions behind them (`fresh_ci_trace`, `reviewed_policy_files`).
- `system.k`: top-level components, ownership globs and dependency boundaries.
- `reasoning.k`: language-agnostic architectural decisions, rejected alternatives and the tradeoff left to human review.
- `core/core.k`: the `language`, `trace_format`, `registry_format` and `config_format` interfaces, safety/consistency invariants (`user_tree_never_mutated`, `in_function_liveness`, `observed_layers`, `deterministic_attribution`) and proof bindings.
- `core/commands.k`: the `command_line` interface, one operation for each command (`init`, `fmt`, `trace`, `check`) and the `onboarding` and `trace_and_check` flows.
- `languages/python.k`: the first target language (`lang_python`, `python_runtime`), the `record_trace` operation, the Python 3.12+ monitoring assumption and the pytest tracing, collection and layer-attribution decisions. Additional languages add a sibling file (e.g. `.ael/languages/<lang>.k`) without changing `intent.k`, `core/core.k` or `reasoning.k`.

## Known unmodeled obligations & tracing limits

`ael check` does not inspect these, so code review and tests cover them:

1. **Manifest dependencies (every crate):** one declared in `Cargo.toml` but not imported. `deptry` checks the Python runtime's `pyproject.toml`.
2. **Hidden imports (every crate):** under `#[cfg(test)]`, through `extern crate` or `importlib`, or of a third-party package under `TYPE_CHECKING`.
3. **Model calls (`constraint.no_llm`):** no LLM SDK or HTTP call is checked.
4. **Standard-library I/O (`component.paths`, `component.lang`, `component.config`, `component.trace`, `component.registry`, `component.diff`, `component.verifier`, `component.report`):** `std::fs` and `std::process`.
5. **Runtime logic (`component.python_runtime`):** `behaviors.toml` parsing, formatting, verification or ceiling checks written inside the plugin (only tracing config keys from `raison.toml` are read).
6. **Python runtime tests:** the spec does not index them, so none of their imports are checked.
7. **Subprocess & child-tracing blind spots (`invariant.observed_layers`, `invariant.deterministic_attribution`):** `os.system`, `os.posix_spawn`, `os.exec*`, `multiprocessing` children, children launched with `python -I`/`-E`, a different Python version, a pre-existing `sitecustomize.py`, or a `SIGKILL` before `atexit` bypass the `Popen` hook or child shim; plain module-level dict caches without `cache_clear()` are not cleared between tests.
8. **Base `allow-skip` transition limit (`decision.base_delta_exemptions`):** a `base` entry that already carried `allow-skip` and executed on `base`, but that the PR causes to skip unconditionally, still counts as unverified in `base` because `base` code is not executed.
9. **Trust assumptions (`assumption.fresh_ci_trace`, `assumption.reviewed_policy_files`):** nothing verifies that CI generated the trace file or that `CODEOWNERS` covers the policy files.
