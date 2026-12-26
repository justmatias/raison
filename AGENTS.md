# Agent guide for raison

raison asks every test for its reason to exist: a small bug that this test catches and no other test does. The contributor rules live in [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md), the architecture lives in [`.ael/`](.ael) (see [ARCHITECTURE.md](ARCHITECTURE.md)), and the design lives in [docs/spec.md](docs/spec.md); this file adds what an agent needs before it edits code.

## Setup, checks and pull requests

Follow [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md) for setup (`mise`), the checks to run, branch and commit names, commit and pull request titles, and the pull request template.

## Rules to know before you edit

- **Architecture and invariants** live in [`.ael/`](.ael); see [Architecture spec](#architecture-spec-ael). `ael check` does not read `Cargo.toml`, so review checks manifest dependencies and the other gaps in [Enforcing isolation](ARCHITECTURE.md#enforcing-isolation).
- **No shortcuts in Rust.** Workspace lints forbid `unsafe` and warn on `unwrap_used`, `expect_used`, `dbg_macro`, and `todo` (denied in CI via `-D warnings`). Propagate errors with structured error types; keep `expect()` out of library and CLI code.
- **Do not hand-edit lockfiles.** Update `Cargo.lock` with `cargo`, `crates/raison-lang-python/runtime/uv.lock` with `uv lock --directory crates/raison-lang-python/runtime`, and `rulepack.lock` with `rulepack packs upgrade`.
- **Keep docs in sync.** When setup, commands, flags, crate seams, or contributor workflows change, update `docs/spec.md`, `.ael/`, `ARCHITECTURE.md`, `.github/CONTRIBUTING.md`, or `AGENTS.md` in the same pull request.
- **No AI attribution.** Never add agent or model co-author trailers or generated-with footers to commits or pull requests.

## Architecture spec (AEL)

`.ael/` records the intent, module boundaries and decisions. [CONTRIBUTING.md](.github/CONTRIBUTING.md#architecture-spec) says how to update it.

- Before you edit a file, run `mise exec -- ael contract <file>`. After you edit, run `mise run ael`.

You may do these without asking:

- Add components, decisions, ownership and test bindings.
- Re-pin a changed test or signature with `ael pin`, or update a binding for a renamed or moved file or test. List each one in the pull request description, with why the boundary or test is not weaker.

Ask first before you remove or loosen a boundary, invariant, constraint or decision, drop a test binding, widen an `owns` or `ignore` glob, or add a waiver. If nobody can answer, leave that part out and raise it in the pull request.

The `ael-*` skills tell you to stop before any change to a committed spec. The rules above take precedence, including for `--allow-spec-edit` on a change they allow. AEL generates those skills, so do not edit them.

## Review rules

A reviewer checks these in every pull request alongside automated linters:

- **Prove it works.** Run the real checks (`mise run lint`, `mise run test`, `mise run deny`, `mise run duplication`, `mise run ael`) and inspect the actual behavior, not just a build exit code.
- **Reuse test setup.** Put shared Python fixtures in `crates/raison-lang-python/runtime/tests/conftest.py` and shared Rust test helpers in test modules instead of duplicating setup.
- **Assert state before and after a change.** A test that changes or removes state must assert the starting state before the action and the resulting state after it.
- **Keep unit tests off the network and real clock.** Use local temporary repositories, fixtures, or injected clocks.
- **Delete a test that cannot fail.** A test that only asserts a mock it just configured proves nothing.
