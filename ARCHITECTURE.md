# Architecture

This document defines the module structure, interfaces, and seams for `raison`, and records how the repository scales when a second target language is added.

For behavior, verdicts, and build order, see [docs/spec.md](docs/spec.md).

## Design principles

- **Deep modules:** keep a small interface over a deep implementation so callers and tests exercise rich behavior without learning internals.
- **Single owner per state:** each piece of state (config, git/scratch view, static syntax, execution sessions, search state, report) has one owning module.
- **Real seams only:** introduce a seam when at least two adapters exist (such as the real Python adapter and an in-memory fake runner in tests), not for hypothetical future adapters.
- **Never mutate the user's repository:** every source rewrite and test execution happens inside an isolated per-worker scratch directory.

## Current structure (single-crate core + thin runtime adapter)

`raison` starts as one Rust crate with strict internal module separation, paired with a thin Python runtime adapter under `python/raison_adapter/`.

```text
src/
├── main.rs                    # Thin entrypoint -> cli::run() -> ExitCode
├── lib.rs                     # Public wiring of modules
├── cli.rs                     # Parses args, maps errors to exit 0/1/2, composes modules
├── config.rs                  # raison.toml parsing, --base-config diff, onboarding notice
├── repo.rs                    # Git merge-base/file reads and isolated per-worker scratch copies
├── lang/
│   ├── mod.rs                 # Static Language interface and shared IR (BreakSite, TestDef, Notice)
│   └── python/                # Only module allowed to import tree-sitter-python
│       ├── mod.rs             # Implements Language for Python
│       ├── breaks.rs          # Break site discovery and inline-switch rewriter
│       ├── tests_ast.rs       # Normalized test-function AST extraction
│       └── env.rs             # Read-only .venv .pth/shim overlay and conftest/pytest notices
├── runner/
│   ├── mod.rs                 # Execution seam: TestRunner and WorkerSession interfaces + IPC protocol
│   └── python.rs              # PythonAdapter: spawns python/raison_adapter/ over JSON lines
├── engine/
│   ├── mod.rs                 # High-level check / trace / audit orchestration
│   ├── diff.rs                # Pure base-vs-head TestDef + collected parameter diff
│   ├── search.rs              # Break scheduler, witness reuse, parallel fan-out, 3-way confirmation
│   └── verdicts.rs            # Pure deterministic verdict resolver and replay_verdicts()
└── report.rs                  # Pure Report -> CLI text renderer (rollups, notices, 5x hint)

tests/
└── architecture_guard.rs      # Enforces that core modules never import tree-sitter-* or lang::python internals

python/raison_adapter/         # Strictly dynamic runtime hooks (no scheduling, verdicts, or AST diffing)
├── __init__.py
├── _runtime.py                # _rz(id) switch, phase/subprocess reach logger, cache_clear() helper
├── plugin.py                  # pytest plugin (trace mode + persistent worker mode, call_only split)
├── protocol.py                # Typed IPC request/response models matching src/runner/mod.rs
└── validate.py                # Target-interpreter compile() check for rewritten files
```

### State ownership

| State | Owning module | Writes to target repo? |
|---|---|---|
| `raison.toml`, base-config diff, CLI flags | `config` | Never |
| `merge-base`, changed/deleted files, per-worker scratch dirs | `repo` | Never (copies into temp scratch dirs) |
| Break sites, rewritten files, normalized test ASTs, harness notices, `.venv` env overlay | `lang::python` (behind `lang`) | Scratch dir only |
| Target-runtime `compile()`, phase-split trace, warm worker processes | `runner` (`PythonAdapter` / `FakeRunner`) | Runs inside scratch dir only |
| Break priority queue, witness cache, confirmation state, search `time-limit`, `break_events` | `engine::search` | None (in-memory) |
| Final verdicts, rolled-up report, exit code (`0`/`1`/`2`) | `engine::verdicts`, `report`, `cli` | None (pure data to stdout) |

### The two seams

1. **Static `Language` interface (`src/lang/mod.rs`):** isolates all `tree-sitter` grammars, break-site rewriting, normalized test-function AST extraction, harness edit notices, and scratch environment overlays behind one deep interface:
   - `id(&self) -> &'static str`
   - `instrument_sources(&self, files: &[SourceFile]) -> Result<Vec<InstrumentedFile>, LangError>`
   - `extract_tests(&self, files: &[SourceFile]) -> Result<Vec<TestDef>, LangError>`
   - `harness_notices(&self, changed_files: &[ChangedFile]) -> Vec<Notice>`
   - `prepare_scratch_env(&self, repo_root: &Path, scratch_dir: &Path) -> Result<ScratchEnv, LangError>`

2. **Execution `TestRunner` / `WorkerSession` seam (`src/runner/mod.rs`):** isolates target-runtime execution behind a language-agnostic protocol satisfied by two real adapters from day one — `PythonAdapter` in production and an in-memory `FakeRunner` in tests (so `engine::search`, witness reuse, timeouts, and three-way confirmation run deterministically without spawning Python):
   - `TestRunner::validate_syntax`, `self_check`, `trace`, `spawn_worker`
   - `WorkerSession::run(&mut self, request: &RunRequest) -> Result<RunResponse, RunnerError>` and `restart`

### Enforcing isolation

`tests/architecture_guard.rs` verifies that:
- `config`, `repo`, `engine`, `report`, and `src/lang/mod.rs` never import `tree-sitter-*` crates or reach into `lang::python` internals.
- `engine::diff`, `engine::verdicts`, and `report` stay pure (no filesystem, git, or subprocess access).
- `python/raison_adapter/` contains only runtime hooks, syntax validation, and IPC protocol handling — no scheduling, verdict logic, or static AST diffing.

## Scaling to multiple languages (future Cargo workspace split)

While Python is the only supported target language, keeping everything in a single Rust crate avoids multi-crate manifest overhead and a hypothetical registry layer.

When a second target language arrives (for example TypeScript/Vitest, Go, or Rust), lift the existing module seams directly into a Cargo workspace without rewriting core logic:

```text
crates/
├── raison-core/               # Language-agnostic core: config, repo, engine, report, Language & TestRunner traits (zero tree-sitter-* deps)
├── raison-lang-python/        # Depends only on raison-core + tree-sitter-python (+ PythonAdapter wiring)
├── raison-lang-<other>/       # One isolated crate per target language; sibling lang crates never depend on each other
├── raison-langs/              # Thin feature-gated catalog registering enabled language crates into a LanguageRegistry
└── raison-cli/                # Thin binary crate wiring CLI args, raison-core, and raison-langs
```

In that workspace layout:
- **Compile-time isolation** replaces module conventions: `raison-core` has zero `tree-sitter-*` or `raison-lang-*` dependencies in `Cargo.toml`, and `raison-lang-*` crates cannot depend on sibling language crates.
- **Static syntax stays in Rust:** every new language adds its `tree-sitter-<lang>` grammar, break rewriter, and normalized test-function AST extractor inside `crates/raison-lang-<lang>/`.
- **Runtime plugins stay tiny:** each new ecosystem only needs a minimal in-process test-runner plugin (phase-split tracing, inline `_rz(id)` switch, cache/state reset, and warm worker loop) speaking the same `TestRunner` IPC protocol defined in `raison-core`.
- **Feature-gated builds:** `raison-langs` registers language crates behind Cargo features (`lang-python`, `lang-typescript`, etc.) so users or tests can build only the languages they need.
