# Architecture

The architecture lives in [`.ael/`](.ael) and `ael check` compares the code with it: crates, module ownership, seams, state owners, design decisions and how to add a language. Read it with:

```bash
mise exec -- ael map                                 # components, boundaries and invariants
mise exec -- ael inspect --kind decision             # why the design is this way
mise exec -- ael inspect interface.test_runner       # one seam; also interface.language
mise exec -- ael inspect component.lang_crates       # a component, such as how to add a language
```

For behavior, verdicts and build order, see [docs/spec.md](docs/spec.md).

Today the repository holds only the empty `raison-core` crate and the empty Python `raison` package; every other piece arrives with the code that needs it.

## Enforcing isolation

The boundaries are the `forbids` entries in [`.ael/system.k`](.ael/system.k), checked against imports.

Review, not `ael check`, catches:

- a dependency declared in `Cargo.toml` or `pyproject.toml` but not imported;
- an import under `#[cfg(test)]`, `extern crate`, `importlib`, or of a third-party package under `TYPE_CHECKING`;
- a third-party crate or package that `.ael/system.k` does not list by exact name, including new grammars and LLM SDKs;
- `std` I/O (`std::fs`, `std::process`) in `engine::diff`, `engine::verdicts` or `report`;
- scheduling, verdict logic or test diffing written inside the Python runtime;
- any import in the Python runtime tests, which the spec does not index.
