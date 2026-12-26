# Agent guide for raison

raison asks every test for its reason to exist: a small bug that this test catches and no other test does. The contributor rules live in [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md), the module structure lives in [ARCHITECTURE.md](ARCHITECTURE.md), and the design lives in [docs/spec.md](docs/spec.md); this file adds what an agent needs before it edits code.

## Setup, checks and pull requests

Follow [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md) for setup (`mise`), the checks to run, branch and commit names, commit and pull request titles, and the pull request template.

## Rules to know before you edit

- **Three-layer seam split.** Follow [ARCHITECTURE.md](ARCHITECTURE.md): keep orchestration, CLI, config parsing, git diffs, scratch copies, break scheduling, verdict resolution, and reporting language-agnostic in the Rust core (`src/`); isolate all static `tree-sitter-*` parsing, normalized test-function AST extraction, break rewriting, and Python environment prep inside `src/lang/python/` behind `Language` (enforced by `tests/architecture_guard.rs`); keep `adapters/python/` strictly runtime-only (`compile()`, `callspec.params` collection, phase-split tracing, and the persistent worker behind `TestRunner`).
- **Keep language manifests out of the root.** Each target language's runtime adapter owns its own manifest and lockfile under `adapters/<language>/` (e.g. `adapters/python/pyproject.toml` and `adapters/python/uv.lock`). Only Rust and repo-wide tooling (`mise.toml`, `.pre-commit-config.yaml`, `.rulepack.toml`, `rulepack.lock`) live at the repository root.
- **No shortcuts in Rust.** `Cargo.toml` forbids `unsafe` and warns on `unwrap_used`, `expect_used`, `dbg_macro`, and `todo` (denied in CI via `-D warnings`). Propagate errors with structured error types; keep `expect()` out of library and CLI code.
- **Never mutate the target repository.** raison's core invariant is that breaks happen only in scratch copies; never write into a user's working tree.
- **Do not hand-edit lockfiles.** Update `Cargo.lock` with `cargo`, `adapters/python/uv.lock` with `uv lock --directory adapters/python`, and `rulepack.lock` with `rulepack packs upgrade`.
- **Keep docs in sync.** When setup, commands, flags, module seams, or contributor workflows change, update `docs/spec.md`, `ARCHITECTURE.md`, `.github/CONTRIBUTING.md`, or `AGENTS.md` in the same pull request.
- **No AI attribution.** Never add agent or model co-author trailers or generated-with footers to commits or pull requests.

## Review rules

A reviewer checks these in every pull request alongside automated linters:

- **Prove it works.** Run the real checks (`mise run lint`, `mise run test`, `mise run deny`, `mise run duplication`) and inspect the actual behavior, not just a build exit code.
- **Reuse test setup.** Put shared Python fixtures in `adapters/python/tests/conftest.py` and shared Rust test helpers in test modules instead of duplicating setup.
- **Assert state before and after a change.** A test that changes or removes state must assert the starting state before the action and the resulting state after it.
- **Keep unit tests off the network and real clock.** Use local temporary repositories, fixtures, or injected clocks.
- **Delete a test that cannot fail.** A test that only asserts a mock it just configured proves nothing.
