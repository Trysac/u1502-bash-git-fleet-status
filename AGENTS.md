# AGENTS.md

Instructions for coding agents (and humans) working on `bash-git-fleet-status`, a Bash utility (`bin/bash-git-fleet-status`).

## Commands

| Task | Command |
|---|---|
| Run every gate (must pass before a PR) | `make ci` (same as `bash scripts/check.sh`) |
| Lint only | `shellcheck` over `bin/`, `lib/`, `scripts/` and `tests/**/*.sh` |
| Tests only | `bats --recursive tests` |

The gate sequence is: shellcheck (style severity, any finding fails), then bats-core. It stops at the first failure.

## Folder map

| Path | Content |
|---|---|
| `bin/bash-git-fleet-status` | The entry script. |
| `lib/` | Sourced helpers, if any. |
| `tests/` | bats-core tests (`*.bats`). Each test builds its own temporary directories and never touches the real repositories it reads. |
| `scripts/check.sh` | The single definition of the gates. |
| `docs/` | Architecture, decisions (ADRs), testing, security, project record, stack. |
| `fabrica.json` | Check command used by the factory and CI. |
| `docs-manifest.json` | Documentation files the docs gate requires. |
| `.github/` | CI wrapper and Dependabot configuration. |

## Conventions

- Bash 4.4 or newer; every script starts with `set -euo pipefail`.
- Standard tools only (`git`, `find`, `awk`, `sed`, `jq` when a JSON output is required).
- Paths with spaces and non-ASCII characters are first-class: quote every expansion and never parse `ls`.
- Write the failing test first; each acceptance item has at least one bats test.
- Every behavior change updates `README.md` usage and `CHANGELOG.md` (Unreleased).
- Conventional Commits (`feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`).

## Limits

- Never push to `main`; work on a branch and open a pull request.
- Do NOT edit `.github/`, `fabrica.json`, `docs-manifest.json`, `scripts/`, `.shellcheckrc` or `Makefile`.
- Never add dependencies: Bash has no package manager in this factory.
