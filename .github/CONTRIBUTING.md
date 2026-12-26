# Contributing to raison

Thanks for helping. Bug reports, ideas and pull requests are all welcome.

- **Spec.** Read [docs/spec.md](../docs/spec.md) before changing behavior or adding features.
- **Issues.** Open an issue before starting a larger change so we agree on the shape first.

## Set up

You need Git and [mise](https://mise.jdx.dev/getting-started.html). `mise.toml`
pins Python, `uv`, Node.js, `cargo-deny`, `pre-commit`, `rulepack`, `ael` and `python-semantic-release`, reads
the Rust toolchain pin from `rust-toolchain.toml`, and defines the tasks below.

```bash
git clone https://github.com/justmatias/raison
cd raison
mise trust                                                              # lets mise read the repository's mise.toml
mise install                                                            # Rust, cargo-deny, Python, uv, Node.js, pre-commit, rulepack, ael, python-semantic-release
mise exec -- uv sync --directory crates/raison-lang-python/runtime      # creates the Python runtime .venv with dev dependencies
mise exec -- pre-commit install                                         # installs the pre-commit and commit-msg hooks
```

[Activate mise in your shell](https://mise.jdx.dev/getting-started.html#activate-mise)
to put these tools on your `PATH` whenever you enter the repository.
Then you can drop the `mise exec --` prefix. `mise tasks` lists the tasks.

## Make a change

See [ARCHITECTURE.md](../ARCHITECTURE.md) for how to read the crates, module ownership and seams from `.ael/`.
Coding agents should also read [AGENTS.md](../AGENTS.md) for the rules a check cannot enforce.

1. Branch from `main` as `type/short-description`, for example `feat/config-parser`. The hooks refuse commits to `main`.
2. Keep each pull request to one logical change, with tests for the behavior it adds or fixes.
3. Before you push, run and fix everything they report:

   ```bash
   mise run lint         # pre-commit hooks, cargo fmt/clippy, and deptry
   mise run test         # Rust and Python runtime tests (Python needs 100% coverage)
   mise run deny         # cargo-deny advisories, licenses, bans and sources
   mise run duplication  # fails when >3% of crates/ or Python runtime source is duplicated
   mise run ael          # ael check and ael vet against .ael/ (see Architecture spec)
   ```

4. Open the pull request and fill in the template.

## Architecture spec

[`.ael/`](../.ael) is the [AEL](https://github.com/0xff-ai/ael) spec that [ARCHITECTURE.md](../ARCHITECTURE.md) points to. `mise run lint`, the pre-commit hook and CI check the code against it.

```bash
mise exec -- ael contract crates/raison-core/src/lib.rs   # what applies to one file
mise run ael                                              # check the code, then review ownership
```

Write it the way [AEL's own `.ael/`](https://github.com/0xff-ai/ael/tree/main/.ael) is written: short statements, only real dependencies, and no prose that code or a test can hold. Update it in the same pull request as the code:

- **A new module or crate** fails as `bind/unowned-file`. In `.ael/system.k`, give its component an `impl.Bind` with `owns` for the path, adding the component first if there is none.
- **A new test** that guards a claim goes in that claim's `verified_by`; narrow or delete the `impl.Gap` it closes. Then run `mise exec -- ael pin` and commit `.ael/ael.pins`.
- **A new design choice** gets a `Decision` in `.ael/reasoning.k`.

While a change to a committed spec is uncommitted, `ael check` exits 3, and so
does the pre-commit hook. After reviewing the change, run
`mise exec -- ael check --strict --allow-spec-edit`, and if it passes, commit with
`SKIP=ael-check git commit`.

## Static analysis in CI

- **Rust workspace:** `cargo fmt --all -- --check`, `cargo clippy --workspace --all-targets --all-features --locked -- -D warnings` (strict pedantic lints, no `unsafe`, no `unwrap()`/`expect()`), `cargo test --workspace --all-targets`, and `cargo deny check`.
- **Python runtime (`crates/raison-lang-python/runtime/`):** `ruff` (cyclomatic complexity <= 10, Refurb, bugbear, print ban), `mypy` strict, `pylint`, `bandit`, `unref`, `deptry`, `pytest` with 100% branch coverage, and `pip-audit`.
- **Repo-wide rules & duplication:** `rulepack lint` (`.rulepack.toml` / `rulepack.lock` at the root, scanning all supported languages) and `jscpd` (3% duplication threshold on `crates/` and `crates/raison-lang-python/runtime/raison/`).
- **Architecture spec:** on pull requests, `ael check --allow-spec-edit --strict --base <merge-base>`, `ael vet` and `ael diff --fail-on-breaking` (listed in the job summary). A removed or loosened promise fails the last one, so an approved one merges only with a repository admin's ruleset bypass.
- **Workflows & repo hygiene:** `actionlint`, `zizmor`, `hookpin`, `gitleaks`, and `validate-pyproject`.

## Commits and pull request titles

Commit subjects and pull request titles follow [Conventional Commits](https://www.conventionalcommits.org/): `type(scope)!: summary`, at most 72 characters, with no trailing period. Write the summary in the imperative mood; review checks this, the hooks do not. The `commit-msg` hook runs [commitlint](https://commitlint.js.org/) with [`.commitlintrc.yaml`](../.commitlintrc.yaml) on each commit message, and the `PR title` workflow runs the same hook on the title. The `no-ai-attribution` hook rejects agent co-author trailers and generated-with footers in commit messages; review checks pull request descriptions.

## Releases

Releases need no manual step. After CI passes on `main`, [python-semantic-release](https://python-semantic-release.readthedocs.io/) reads the commits since the last release, writes the next version and `CHANGELOG.md`, pushes a `chore(release)` commit and creates the `vX.Y.Z` tag and GitHub release. `feat`, `fix` and `perf` commits make a release; before 1.0, `feat` and breaking changes bump the minor version, `fix` and `perf` the patch.

Do not edit a version number or `CHANGELOG.md` by hand. [`releaserc.toml`](../releaserc.toml) lists every file that holds the version; a new one goes there in the pull request that adds it: a TOML field in `version_toml`, and a `raison@vX.Y.Z` or `rev: vX.Y.Z` reference in a README or other page in `version_variables`.

The `versioning` job pushes with the `GH_TOKEN` secret: a token of a repository admin with read and write access to contents, because the `main` ruleset lets only admins push without a pull request.
