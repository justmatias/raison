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

[`.ael/README.md`](.ael/README.md) lists what `ael check` cannot see.
