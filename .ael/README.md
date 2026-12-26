# raison specification (`.ael/`)

This specification models raison's Cargo workspace and Python runtime, and `ael check` and `ael vet` verify it. Most of the code it describes is still planned. It follows the layout and style of [AEL's own specification](https://github.com/0xff-ai/ael/tree/main/.ael).

- `intent.k`: requirements, constraints and assumptions.
- `system.k`: components, their boundaries and the files they own; external dependencies last.
- `reasoning.k`: decisions.
- `core/core.k`: the core crate's interfaces, invariant and test gaps. Add a folder like it when another area gets contracts of its own.

## Known unmodeled obligations

`ael check` does not catch these, so review does:

1. **Manifest dependencies (every crate):** one declared in `Cargo.toml` but not imported. `deptry` checks the Python runtime's `pyproject.toml`.
2. **Hidden imports (every crate):** under `#[cfg(test)]`, through `extern crate` or `importlib`, or of a third-party package under `TYPE_CHECKING`.
3. **Unlisted packages (`component.tree_sitter`):** a grammar that `system.k` does not name, until someone adds it.
4. **Model calls (`constraint.no_llm`):** no LLM SDK or HTTP call is checked.
5. **Standard-library I/O (`component.diff`, `component.verdicts`, `component.report`):** `std::fs` and `std::process`.
6. **Runtime logic (`component.python_runtime`):** scheduling, verdict logic or test diffing written inside the plugin.
7. **Python runtime tests:** the spec does not index them, so none of their imports are checked.
