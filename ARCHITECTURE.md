# Architecture

The architecture lives in [`.ael/`](.ael) and `ael check` compares the code with it: crates, module ownership, seams and design decisions. Read it with:

```bash
mise exec -- ael map                                 # components, boundaries and invariants
mise exec -- ael inspect --kind decision             # why the design is this way
mise exec -- ael inspect interface.trace_format      # one seam; also interface.language and interface.command_line
mise exec -- ael inspect flow.trace_and_check        # how one traced test run becomes a verdict
mise exec -- ael inspect component.lang_crates       # one component and the rules it must obey
```

For the high-level design and commands, see [docs/spec.md](docs/spec.md). For the MVP build order, see GitHub issues `#27`–`#38`.

The workspace isolates a language-agnostic Rust core (`crates/raison-core/` — config, versioned trace JSON parsing, registry parsing/formatting/scaffolding, Git `merge-base` loading, path normalization, pure verification and reporting) from self-contained target-language crates. Each language supplies a lightweight Rust crate (`interface.language`) and a thin test-runner tracer plugin emitting the versioned trace JSON (`interface.trace_format`); `raison` never spawns or wraps a test runner. Python 3.12+ is the first target language (`crates/raison-lang-python/` and its `pytest11` runtime plugin in `crates/raison-lang-python/runtime/`, specified under [`.ael/languages/python.k`](.ael/languages/python.k)).

Today the repository holds only the empty `raison-core` crate and the empty Python `raison` package; every other piece arrives with the code that needs it.

[`.ael/README.md`](.ael/README.md) lists what `ael check` cannot see.
