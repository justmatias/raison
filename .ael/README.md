# raison specification (`.ael/`)

This specification models raison's Cargo workspace and Python runtime, and `ael check` and `ael vet` verify it. Most of the code it describes is still planned.

- `intent.k`: requirements and constraints.
- `system.k`: components, their boundaries and the files they own; external dependencies last.
- `reasoning.k`: decisions.
- `core/core.k`: the core crate's interfaces and invariant. Add a folder like it when another area gets contracts of its own.

## Known unmodeled obligations

`ael check` does not catch these, so review does:

- a dependency declared in `Cargo.toml` or `pyproject.toml` but not imported;
- an import under `#[cfg(test)]`, `extern crate`, `importlib`, or of a third-party package under `TYPE_CHECKING`;
- a third-party crate or package that `.ael/system.k` does not list by exact name, including new grammars and LLM SDKs;
- `std` I/O (`std::fs`, `std::process`) in `engine::diff`, `engine::verdicts` or `report`;
- scheduling, verdict logic or test diffing written inside the Python runtime;
- any import in the Python runtime tests, which the spec does not index.
