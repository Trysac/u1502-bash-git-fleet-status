# Testing

- Gate: `make ci` runs shellcheck, then bats-core over `tests/`.
- Each test creates its own temporary repositories (paths with spaces and non-ASCII names included) and checks that
  no file in them changed.
- Coverage: no line coverage is measured for Bash (no tool is pinned); see docs/PROJECT.md.
