# Architecture

The architecture lives in [`.ael/`](.ael) and `ael check` compares the code with it: crates, module ownership, seams and design decisions. Read it with:

```bash
mise exec -- ael map                                 # components, boundaries and invariants
mise exec -- ael inspect --kind decision             # why the design is this way
mise exec -- ael inspect interface.trace_format      # one seam; also interface.language
mise exec -- ael inspect component.lang_crates       # one component and the rules it must obey
```

For the high-level design and commands, see [docs/spec.md](docs/spec.md). For the MVP build order, see GitHub issues `#27`–`#38`.

The workspace isolates a language-agnostic Rust core (`crates/raison-core/` — config, versioned trace JSON parsing, registry parsing/formatting/scaffolding, Git `merge-base` loading, pure verification and reporting), one lightweight language crate per target language (`crates/raison-lang-python/` — path normalization, `.py` line counting, pytest harness notices and behavior naming), and a thin Python 3.12+ `pytest11` runtime plugin (`crates/raison-lang-python/runtime/` — `sys.monitoring` tracing, fixture attribution, pre-deselection collection, ignore/narrowing guards, child subprocess shims and `xdist` merging into `--raison-trace=<file>`). `raison` never spawns or wraps a test runner.

Today the repository holds only the empty `raison-core` crate and the empty Python `raison` package; every other piece arrives with the code that needs it.

[`.ael/README.md`](.ael/README.md) lists what `ael check` cannot see.
