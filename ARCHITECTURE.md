# Architecture

This document defines the Cargo workspace structure, module ownership, interfaces, and seams for `raison`.

For behavior, verdicts, and build order, see [docs/spec.md](docs/spec.md).

## Design principles

- **Deep modules:** keep a small interface over a deep implementation so callers and tests exercise rich behavior without learning internals.
- **Single owner per state:** each piece of state (config, git/scratch view, static syntax, execution sessions, search state, report) has one owning crate and module.
- **Language isolation:** `raison-core` has zero `tree-sitter-*` or language-crate dependencies; each target language lives in one self-contained `crates/raison-lang-<language>/` crate alongside its thin `runtime/` plugin.
- **Real seams:** the `TestRunner` / `WorkerSession` execution seam has two real adapters from day one (`PythonAdapter` in production, `FakeRunner` in unit/integration tests).
- **Never mutate the user's repository:** every source rewrite and test execution happens inside an isolated per-worker scratch directory.

## Workspace structure

This is the target layout. Today the repository holds only the empty `raison-core` crate and the empty Python `raison` package; every other piece arrives with the code that needs it.

```text
.
├── Cargo.toml                         # Workspace root (shared versions + strict workspace lints)
├── Cargo.lock / rust-toolchain.toml / rustfmt.toml / deny.toml
├── mise.toml / .pre-commit-config.yaml / .commitlintrc.yaml / .rulepack.toml / rulepack.lock
└── crates/
    ├── raison-core/                   # Language-agnostic core (zero tree-sitter-* or raison-lang-* deps)
    │   ├── Cargo.toml
    │   └── src/
    │       ├── lib.rs
    │       ├── config.rs              # raison.toml parsing, --base-config diff, onboarding notice
    │       ├── repo.rs                # Git merge-base/file reads and isolated per-worker scratch copies
    │       ├── lang.rs                # Static Language interface and shared IR (BreakSite, TestDef, Notice)
    │       ├── runner.rs              # Execution seam: TestRunner, WorkerSession, IPC protocol types
    │       ├── engine/
    │       │   ├── mod.rs             # High-level check / trace / audit orchestration
    │       │   ├── diff.rs            # Pure base-vs-head TestDef + collected parameter diff
    │       │   ├── search.rs          # Break scheduler, witness reuse, parallel fan-out, 3-way confirmation
    │       │   └── verdicts.rs        # Pure deterministic verdict resolver and replay_verdicts()
    │       └── report.rs              # Pure Report -> CLI text renderer (rollups, notices, 5x hint)
    ├── raison-lang-python/            # Everything Python in one crate (depends ONLY on raison-core + tree-sitter-python)
    │   ├── Cargo.toml
    │   ├── src/
    │   │   ├── lib.rs                 # Registers PythonLanguage + PythonAdapter
    │   │   ├── breaks.rs              # Break site discovery and inline-switch rewriter
    │   │   ├── tests_ast.rs           # Normalized test-function AST extraction
    │   │   ├── env.rs                 # Read-only .venv .pth/shim overlay and conftest/pytest notices
    │   │   └── runner.rs              # PythonAdapter: spawns runtime/raison over JSON lines
    │   └── runtime/                   # Self-contained Python runtime plugin (strictly dynamic hooks)
    │       ├── pyproject.toml         # Python runtime manifest and linter/test config
    │       ├── uv.lock
    │       ├── raison/
    │       │   ├── __init__.py
    │       │   ├── _runtime.py        # _rz(id) switch, phase/subprocess reach logger, cache_clear() helper
    │       │   ├── plugin.py          # pytest plugin (trace mode + persistent worker mode, call_only split)
    │       │   ├── protocol.py        # Typed IPC request/response models matching raison_core::runner
    │       │   └── validate.py        # Target-interpreter compile() check for rewritten files
    │       └── tests/
    ├── raison-langs/                  # Thin feature-gated catalog registering enabled language crates
    │   ├── Cargo.toml                 # Features: default = ["lang-python"]
    │   └── src/lib.rs                 # builtin_languages() / registry wiring
    └── raison-cli/                    # Thin binary crate (`raison`), depends only on raison-core + raison-langs
        ├── Cargo.toml
        └── src/main.rs                # Parses CLI args, maps errors to exit 0/1/2, invokes raison-core
```

### State ownership

| State | Owning crate / module | Writes to target repo? |
|---|---|---|
| `raison.toml`, base-config diff, CLI flags | `raison-core::config` + `raison-cli` | Never |
| `merge-base`, changed/deleted files, per-worker scratch dirs | `raison-core::repo` | Never (copies into temp scratch dirs) |
| Break sites, rewritten files, normalized test ASTs, harness notices, `.venv` env overlay | `raison-lang-python` (behind `raison_core::lang::Language`) | Scratch dir only |
| Target-runtime `compile()`, phase-split trace, warm worker processes | `raison-lang-python` (`PythonAdapter` + `runtime/raison/`) behind `raison_core::runner::TestRunner` | Runs inside scratch dir only |
| Break priority queue, witness cache, confirmation state, search `time-limit`, `break_events` | `raison-core::engine::search` | None (in-memory) |
| Final verdicts, rolled-up report, exit code (`0`/`1`/`2`) | `raison-core::engine::verdicts`, `raison-core::report`, `raison-cli` | None (pure data to stdout) |

### The two seams

1. **Static `Language` interface (`crates/raison-core/src/lang.rs`):** isolates all `tree-sitter` grammars, break-site rewriting, normalized test-function AST extraction, harness edit notices, and scratch environment overlays behind one deep interface:
   - `id(&self) -> &'static str`
   - `instrument_sources(&self, files: &[SourceFile]) -> Result<Vec<InstrumentedFile>, LangError>`
   - `extract_tests(&self, files: &[SourceFile]) -> Result<Vec<TestDef>, LangError>`
   - `harness_notices(&self, changed_files: &[ChangedFile]) -> Vec<Notice>`
   - `prepare_scratch_env(&self, repo_root: &Path, scratch_dir: &Path) -> Result<ScratchEnv, LangError>`

2. **Execution `TestRunner` / `WorkerSession` seam (`crates/raison-core/src/runner.rs`):** isolates target-runtime execution behind a language-agnostic protocol satisfied by `PythonAdapter` in production and an in-memory `FakeRunner` in tests (so `engine::search`, witness reuse, timeouts, and three-way confirmation run deterministically without spawning Python):
   - `TestRunner::validate_syntax`, `self_check`, `trace`, `spawn_worker`
   - `WorkerSession::run(&mut self, request: &RunRequest) -> Result<RunResponse, RunnerError>` and `restart`

### Enforcing isolation

`ael check` compares imports with the boundaries in [`.ael/system.k`](.ael/system.k):
- `raison-core` never depends on `tree-sitter-*`, `raison-lang-*`, or `raison-langs`.
- `raison-lang-*` crates depend on `raison-core` and never depend on sibling `raison-lang-*` crates or `raison-langs`.
- `raison-langs` depends only on `raison-core` and feature-gated `raison-lang-*` crates.
- `raison-cli` never depends directly on `raison-lang-*` or `tree-sitter-*`.
- `crates/raison-lang-python/runtime/raison/` contains only runtime hooks, syntax validation, and IPC protocol handling — no scheduling, verdict logic, or static AST diffing.

Review, not `ael check`, catches:

- a dependency declared in `Cargo.toml` or `pyproject.toml` but not imported;
- an import under `#[cfg(test)]`, `extern crate`, `importlib`, or of a third-party package under `TYPE_CHECKING`;
- a third-party crate or package that `.ael/system.k` does not list by exact name, including new grammars and LLM SDKs;
- `std` I/O (`std::fs`, `std::process`) in `engine::diff`, `engine::verdicts` or `report`;
- scheduling, verdict logic or test diffing written inside the Python runtime;
- any import in the Python runtime tests, which the spec does not index.

## Adding a new target language

Adding another language (for example TypeScript/Vitest, Go, or Rust) requires no changes to `raison-core` or `raison-cli`:

1. Create `crates/raison-lang-<language>/` depending only on `raison-core` and `tree-sitter-<language>`.
2. Implement `raison_core::lang::Language` (static break rewriting, normalized test-function AST extraction, harness notices, scratch env prep) and `raison_core::runner::TestRunner`.
3. If the language needs an in-process test-runner hook, place its thin runtime plugin and manifest inside `crates/raison-lang-<language>/runtime/` so the repository root stays clean.
4. Register the crate behind a Cargo feature (`lang-<language>`) in `crates/raison-langs/`.
5. Add its component to `.ael/system.k` with `parent = ref.component("lang_crates")`, which forbids sibling imports.
