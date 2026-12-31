#!/usr/bin/env bash
# The single definition of the repository gates, stopping at the first failure:
#   1. shellcheck (lint, warnings fail), 2. bats-core (tests),
#   3. Semgrep CE with the factory's own rules only, 4. OSV-Scanner over osv-scanner.toml.
# Needs shellcheck and bats on PATH (the factory's gates image pins both). A security scanner that is not
# installed is skipped locally and fails when FABRICA_CI=1 (the CI conformance job sets it).
set -euo pipefail

cd "$(dirname "$0")/.."

# Every gate ends with one "<gate>: ok|FAILED|SKIPPED" line: the factory records gate rounds from these headers.
gate=""
finish() {
  local rc=$?
  if [ "$rc" -ne 0 ] && [ -n "$gate" ]; then
    echo "$gate: FAILED"
  fi
}
trap finish EXIT

for tool in shellcheck bats; do
  command -v "$tool" > /dev/null || { echo "check: $tool is not installed" >&2; exit 1; }
done

missing_scanner() {
  if [ "${FABRICA_CI:-}" = "1" ]; then
    echo "$1 is not installed (required when FABRICA_CI=1)" >&2
    return 1
  fi
  echo "skipped: $1 not installed"
  echo "$gate: SKIPPED"
}

gate="lint"
echo "== lint: shellcheck"
mapfile -t scripts < <(find bin lib scripts -type f 2> /dev/null | sort; find tests -type f \( -name '*.sh' -o -name '*.bash' \) 2> /dev/null | sort)
if [ "${#scripts[@]}" -gt 0 ]; then
  shellcheck --severity=style "${scripts[@]}"
fi
echo "$gate: ok"

gate="tests"
echo "== tests: bats"
bats --recursive tests
echo "$gate: ok"

gate="semgrep"
echo "== security: semgrep (factory rules only)"
if command -v semgrep > /dev/null; then
  # The rules read any text file, so their own patterns match them: the rules folder is not a target.
  semgrep scan --config .semgrep/factory-rules.yml --error --severity ERROR --metrics off \
    --disable-version-check --disable-nosem --quiet --exclude .semgrep .
  echo "$gate: ok"
else
  missing_scanner semgrep
fi

gate="osv"
echo "== security: osv-scanner (osv-scanner.toml)"
if command -v osv-scanner > /dev/null; then
  rc=0
  osv-scanner scan source --config=osv-scanner.toml --recursive . || rc=$?
  # 128: no package sources in the repository (a bash utility has no dependencies), so nothing to scan.
  if [ "$rc" -eq 128 ]; then
    echo "osv-scanner: no package sources to scan"
  elif [ "$rc" -ne 0 ]; then
    exit "$rc"
  fi
  echo "$gate: ok"
else
  missing_scanner osv-scanner
fi
