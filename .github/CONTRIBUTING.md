# Contributing to raison

Thanks for helping. Bug reports, ideas and pull requests are all welcome.

- **Spec.** Read [docs/spec.md](../docs/spec.md) before changing behavior or adding features.
- **Issues.** Open an issue before starting a larger change so we agree on the shape first.

## Set up

You need Git and [mise](https://mise.jdx.dev/getting-started.html). `mise.toml`
pins Python, `uv`, Node.js, `cargo-deny`, `pre-commit` and `rulepack`, reads
the Rust toolchain pin from `rust-toolchain.toml`, and defines the tasks below.

```bash
git clone https://github.com/justmatias/raison
cd raison
mise trust                                                              # lets mise read the repository's mise.toml
mise install                                                            # Rust, cargo-deny, Python, uv, Node.js, pre-commit, rulepack
mise exec -- uv sync --directory crates/raison-lang-python/runtime      # creates the Python runtime .venv with dev dependencies
mise exec -- pre-commit install                                         # installs the pre-commit and commit-msg hooks
```

[Activate mise in your shell](https://mise.jdx.dev/getting-started.html#activate-mise)
to put these tools on your `PATH` whenever you enter the repository.
Then you can drop the `mise exec --` prefix. `mise tasks` lists the tasks.

## Make a change

See [ARCHITECTURE.md](../ARCHITECTURE.md) for the Cargo workspace crates, module ownership, and seams (`Language` and `TestRunner`).
Coding agents should also read [AGENTS.md](../AGENTS.md) for the rules a check cannot enforce.

1. Branch from `main` as `type/short-description`, for example `feat/config-parser`. The hooks refuse commits to `main`.
2. Keep each pull request to one logical change, with tests for the behavior it adds or fixes.
3. Before you push, run and fix everything they report:

   ```bash
   mise run lint         # every pre-commit hook on every file (Rust, Python, workflows, secrets)
   mise run test         # Rust workspace tests and Python runtime tests (100% coverage minimum)
   mise run deny         # cargo-deny advisories, licenses, bans and sources
   mise run duplication  # fails when >3% of crates/ or Python runtime source is duplicated
   ```

4. Open the pull request and fill in the template.

## Static analysis in CI

- **Rust workspace:** `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets --all-features -- -D warnings` (strict pedantic lints, no `unsafe`, no `unwrap()`/`expect()`), `cargo test --workspace --all-targets` (including `crates/raison-langs/tests/architecture_guard.rs`), and `cargo deny check`.
- **Python runtime (`crates/raison-lang-python/runtime/`):** `ruff` (cyclomatic complexity <= 10, Refurb, bugbear, print ban), `mypy` strict, `pylint`, `bandit`, `unref`, `deptry`, `pytest` with 100% branch coverage, and `pip-audit`.
- **Repo-wide rules & duplication:** `rulepack lint` (`.rulepack.toml` / `rulepack.lock` at the root, scanning all supported languages) and `jscpd` (3% duplication threshold on `crates/` and `crates/raison-lang-python/runtime/_raison/`).
- **Workflows & repo hygiene:** `actionlint`, `zizmor`, `hookpin`, `gitleaks`, and `validate-pyproject`.

## Commits and pull request titles

Commit subjects and pull request titles follow [Conventional Commits](https://www.conventionalcommits.org/): `type(scope)!: summary`, in the imperative mood, at most 72 characters, with no trailing period. The `commit-msg` hook runs [commitlint](https://commitlint.js.org/) with [`.commitlintrc.yaml`](../.commitlintrc.yaml) on each commit message, and the `PR title` workflow runs the same hook on the title.
