#!/usr/bin/env bats
# Every test builds its own temporary repositories; nothing outside them is read.

bats_require_minimum_version 1.5.0

setup() {
  BIN="$BATS_TEST_DIRNAME/../bin/bash-git-fleet-status"
  ROOT="$BATS_TEST_TMPDIR/fleet"
  mkdir -p "$ROOT"
  # Keep the developer's own git settings out of the results.
  export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$BATS_TEST_TMPDIR/gitconfig"
  git config --file "$GIT_CONFIG_GLOBAL" user.email "test@example.com"
  git config --file "$GIT_CONFIG_GLOBAL" user.name "Test User"
}

make_repo() {
  git init -q "$1"
  echo "first" > "$1/file"
  git -C "$1" add file
  git -C "$1" commit -q -m "first commit"
}

# make_clone PATH: a clean repository with an upstream.
make_clone() {
  make_repo "$BATS_TEST_TMPDIR/origin"
  git clone -q "$BATS_TEST_TMPDIR/origin" "$1"
}

commit_times() {
  local number
  for ((number = 1; number <= $2; number++)); do
    git -C "$1" commit -q --allow-empty -m "commit $number"
  done
}

hashes() {
  (cd "$1" && find . -type f -print0 | sort -z | xargs -0 sha256sum)
}

# Parses $output as JSON and prints one path from it, for example `json 0.dirty`.
json() {
  if python3 -c '' 2> /dev/null; then
    python3 -c '
import json, sys
value = json.loads(sys.stdin.buffer.read().decode("utf-8"))
for key in filter(None, sys.argv[1].split(".")):
    value = len(value) if key == "length" else value[int(key) if key.isdigit() else key]
print(json.dumps(value))' "$1" <<< "$output"
  else
    node -e '
const text = require("fs").readFileSync(0);
let value = JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(text));
for (const key of process.argv[1].split(".").filter(Boolean)) value = value[key];
console.log(JSON.stringify(value));' "$1" <<< "$output"
  fi
}

# --- Acceptance ---

@test "reports repos in paths with spaces and accents" {
  make_repo "$ROOT/mis proyectos/canción número 1"
  make_repo "$ROOT/mis proyectos/año nuevo"
  run bash "$BIN" "$ROOT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"  $ROOT/mis proyectos/canción número 1"* ]]
  [[ "$output" == *"  $ROOT/mis proyectos/año nuevo"* ]]
  [ "${#lines[@]}" -eq 3 ]
  run bash "$BIN" --json "$ROOT"
  [ "$(json 0.dirty)" = false ]
  [[ "$output" == *"/canción número 1\""* ]]
}

@test "non-empty git status --porcelain marks dirty and three unpushed commits give ahead=3" {
  make_clone "$ROOT/clone"
  run bash "$BIN" "$ROOT"
  [[ "${lines[1]}" == "-      -  "* ]]
  commit_times "$ROOT/clone" 3
  echo "change" > "$ROOT/clone/untracked"
  [ -n "$(git -C "$ROOT/clone" status --porcelain)" ]
  run bash "$BIN" "$ROOT"
  [ "$status" -eq 0 ]
  [[ "${lines[1]}" == "dirty  ahead=3  "* ]]
  run bash "$BIN" --json "$ROOT"
  [ "$(json 0.dirty)" = true ]
  [ "$(json 0.ahead)" = 3 ]
  [ "$(json 0.no_upstream)" = false ]
}

@test "json output is a valid array with one entry per repo" {
  make_repo "$ROOT/c"
  make_repo "$ROOT/a"
  make_repo "$ROOT/b"
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json length)" = 3 ]
  # The order is fixed, so two reports can be compared.
  [ "$(json 0.path)" = "\"$ROOT/a\"" ]
  [ "$(json 2.path)" = "\"$ROOT/c\"" ]
}

@test "report leaves every file hash unchanged" {
  make_clone "$ROOT/clone"
  echo "stash me" > "$ROOT/clone/file"
  git -C "$ROOT/clone" stash -q
  echo "extra" > "$ROOT/clone/other"
  # A changed timestamp is what makes a plain git status rewrite the index.
  touch -d "2020-01-01 00:00:00" "$ROOT/clone/file"
  before="$(hashes "$ROOT")"
  [[ "$before" == *".git/index"* ]]
  run bash "$BIN" "$ROOT"
  [ "$status" -eq 0 ]
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$before" = "$(hashes "$ROOT")" ]
}

@test "missing folder exits 2" {
  run --separate-stderr bash "$BIN" "$ROOT/nowhere"
  [ "$status" -eq 2 ]
  [ -z "$output" ]
  [ "$stderr" = "bash-git-fleet-status: not a folder: $ROOT/nowhere" ]
}

@test "shellcheck reports nothing" {
  run shellcheck --severity=style "$BIN"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# --- What is reported ---

@test "a modified, a staged and a deleted file are dirty" {
  for name in modified staged deleted; do make_repo "$ROOT/$name"; done
  echo "x" > "$ROOT/modified/file"
  echo "x" > "$ROOT/staged/new"
  git -C "$ROOT/staged" add new
  rm "$ROOT/deleted/file"
  run bash "$BIN" --json "$ROOT"
  for index in 0 1 2; do [ "$(json "$index.dirty")" = true ]; done
}

@test "a branch without upstream has no ahead count" {
  make_repo "$ROOT/repo"
  run bash "$BIN" --json "$ROOT"
  [ "$(json 0.no_upstream)" = true ]
  [ "$(json 0.ahead)" = null ]
  run bash "$BIN" "$ROOT"
  [[ "${lines[1]}" == "-      no-upstream  "* ]]
}

@test "a detached HEAD and a deleted upstream count as no upstream" {
  make_clone "$ROOT/detached"
  git clone -q "$BATS_TEST_TMPDIR/origin" "$ROOT/gone"
  git -C "$ROOT/detached" checkout -q --detach
  git -C "$ROOT/gone" update-ref -d "$(git -C "$ROOT/gone" rev-parse --symbolic-full-name '@{upstream}')"
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json 0.no_upstream)" = true ]
  [ "$(json 1.no_upstream)" = true ]
  [ "$(json 1.error)" = null ]
}

@test "repos without commits are reported" {
  git init -q "$ROOT/alone"
  git init -q --bare "$BATS_TEST_TMPDIR/empty.git"
  git clone -q "$BATS_TEST_TMPDIR/empty.git" "$ROOT/cloned" 2> /dev/null
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json 0.no_upstream)" = true ]
  [ "$(json 1.no_upstream)" = false ]
  [ "$(json 1.ahead)" = 0 ]
}

@test "stash entries are counted" {
  make_repo "$ROOT/repo"
  for text in one two; do
    echo "$text" > "$ROOT/repo/file"
    git -C "$ROOT/repo" stash -q
  done
  run bash "$BIN" --json "$ROOT"
  [ "$(json 0.stash_count)" = 2 ]
  run bash "$BIN" "$ROOT"
  [[ "$output" == *"  stash=2  "* ]]
}

@test "only an old index.lock is stale" {
  make_repo "$ROOT/new"
  make_repo "$ROOT/old"
  touch "$ROOT/new/.git/index.lock"
  touch -d "2020-01-01 00:00:00" "$ROOT/old/.git/index.lock"
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json 0.stale_lock)" = false ]
  [ "$(json 1.stale_lock)" = true ]
  run bash "$BIN" "$ROOT"
  [[ "${lines[2]}" == *"  index.lock  "* ]]
}

@test "a linked worktree is reported with its own lock" {
  make_repo "$ROOT/main"
  git -C "$ROOT/main" worktree add -q "$ROOT/side" 2> /dev/null
  touch -d "2020-01-01 00:00:00" "$ROOT/main/.git/worktrees/side/index.lock"
  run bash "$BIN" --json "$ROOT"
  [ "$(json length)" = 2 ]
  [ "$(json 0.stale_lock)" = false ]
  [ "$(json 1.stale_lock)" = true ]
}

@test "a repo that cannot be read is reported and the others too" {
  make_repo "$ROOT/broken"
  make_repo "$ROOT/good"
  echo "not a config [" > "$ROOT/broken/.git/config"
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json length)" = 2 ]
  [[ "$(json 0.error)" == *"bad config"* ]]
  [ "$(json 0.dirty)" = null ]
  [ "$(json 1.error)" = null ]
  run bash "$BIN" "$ROOT"
  [[ "${lines[1]}" == "?      ?  "*"[error: fatal: bad config"* ]]
}

@test "a damaged .git does not report the repo around it" {
  make_repo "$ROOT/outer"
  mkdir -p "$ROOT/outer/inner/.git"
  run bash "$BIN" --json "$ROOT"
  [ "$(json length)" = 2 ]
  [ "$(json 1.error)" = '"its .git is not a git repository"' ]
}

# --- Safety ---

@test "a program named in core.fsmonitor is not run" {
  make_repo "$ROOT/repo"
  printf '#!/bin/sh\ntouch "%s"\n' "$BATS_TEST_TMPDIR/ran" > "$BATS_TEST_TMPDIR/monitor"
  chmod +x "$BATS_TEST_TMPDIR/monitor"
  git -C "$ROOT/repo" config core.fsmonitor "$BATS_TEST_TMPDIR/monitor"
  run bash "$BIN" "$ROOT"
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/ran" ]
}

# make_filter PATH: a program that says it ran, usable as a clean filter.
make_filter() {
  printf '#!/bin/sh\ntouch "%s"\ncat\n' "$BATS_TEST_TMPDIR/ran" > "$1"
  chmod +x "$1"
}

@test "filters a repository defines are not run and changes are still seen" {
  make_filter "$BATS_TEST_TMPDIR/filter"
  for key in clean process; do
    make_repo "$ROOT/$key"
    echo "* filter=my.own" > "$ROOT/$key/.git/info/attributes"
    git -C "$ROOT/$key" config "filter.my.own.$key" "'$BATS_TEST_TMPDIR/filter'"
    git -C "$ROOT/$key" config filter.my.own.required true
    echo "other" > "$ROOT/$key/file"
  done
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json 0.dirty)" = true ]
  [ "$(json 1.dirty)" = true ]
  [ "$(json 1.error)" = null ]
  [ ! -e "$BATS_TEST_TMPDIR/ran" ]
}

@test "a filter name that cannot be disabled is reported and not run" {
  make_filter "$BATS_TEST_TMPDIR/filter"
  make_repo "$ROOT/repo"
  echo "* filter=a=b" > "$ROOT/repo/.git/info/attributes"
  printf '[filter "a=b"]\n\tclean = "%s"\n' "$BATS_TEST_TMPDIR/filter" >> "$ROOT/repo/.git/config"
  echo "other" > "$ROOT/repo/file"
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$(json 0.dirty)" = null ]
  [[ "$(json 0.error)" == *"filter with = in the name"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/ran" ]
}

@test "the user's own filters still run" {
  make_repo "$ROOT/repo"
  echo "* filter=upper" > "$ROOT/repo/.git/info/attributes"
  git config --file "$GIT_CONFIG_GLOBAL" filter.upper.clean "tr A-Z a-z"
  echo "FIRST" > "$ROOT/repo/file"
  run bash "$BIN" --json "$ROOT"
  [ "$(json 0.dirty)" = false ]
}

@test "a signature checker named by a repository is not run" {
  make_filter "$BATS_TEST_TMPDIR/checker"
  make_repo "$ROOT/repo"
  signed="$({
    echo "tree $(git -C "$ROOT/repo" rev-parse 'HEAD^{tree}')"
    echo "author T <t@example.com> 1700000000 +0000"
    echo "committer T <t@example.com> 1700000000 +0000"
    printf 'gpgsig -----BEGIN PGP SIGNATURE-----\n \n x\n -----END PGP SIGNATURE-----\n\nstash\n'
  } | git -C "$ROOT/repo" hash-object -t commit -w --stdin)"
  git -C "$ROOT/repo" update-ref --create-reflog -m stash refs/stash "$signed"
  git -C "$ROOT/repo" config log.showSignature true
  git -C "$ROOT/repo" config gpg.program "$BATS_TEST_TMPDIR/checker"
  run bash "$BIN" --json "$ROOT"
  [ "$(json 0.stash_count)" = 1 ]
  [ ! -e "$BATS_TEST_TMPDIR/ran" ]
}

@test "a submodule's filter is not run and its changes are in its own row" {
  make_filter "$BATS_TEST_TMPDIR/filter"
  make_repo "$BATS_TEST_TMPDIR/library"
  make_repo "$ROOT/repo"
  git -C "$ROOT/repo" -c protocol.file.allow=always submodule --quiet add "$BATS_TEST_TMPDIR/library" sub
  git -C "$ROOT/repo" commit -q -m "add submodule"
  echo "* filter=own" > "$ROOT/repo/.git/modules/sub/info/attributes"
  git -C "$ROOT/repo/sub" config filter.own.clean "'$BATS_TEST_TMPDIR/filter'"
  echo "other" > "$ROOT/repo/sub/file"
  run bash "$BIN" --json "$ROOT"
  [ "$(json length)" = 2 ]
  [ "$(json 0.dirty)" = false ]
  [ "$(json 1.dirty)" = true ]
  [ ! -e "$BATS_TEST_TMPDIR/ran" ]
}

@test "GIT_DIR from a git hook does not redirect the report" {
  make_repo "$ROOT/clean"
  make_repo "$BATS_TEST_TMPDIR/other"
  echo "x" > "$BATS_TEST_TMPDIR/other/file"
  GIT_DIR="$BATS_TEST_TMPDIR/other/.git" GIT_WORK_TREE="$BATS_TEST_TMPDIR/other" \
    run bash "$BIN" --json "$ROOT"
  [ "$(json length)" = 1 ]
  [ "$(json 0.dirty)" = false ]
}

@test "quotes, backslashes and control characters in a path stay valid" {
  if [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then skip "Windows does not allow these characters in a name"; fi
  name=$'tab\there\nline\e[31m "q" \\ \xff'
  make_repo "$ROOT/$name"
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [[ "$(json 0.path)" == *'tab\there\nline\u001b[31m'* ]]
  [[ "$(json 0.path)" == *'\"q\" \\ '* ]]
  run bash "$BIN" "$ROOT"
  [ "${#lines[@]}" -eq 2 ]
  [[ "$output" != *$'\e'* ]]
}

@test "only the invalid bytes of a path are replaced" {
  if [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then skip "Windows does not allow these bytes in a name"; fi
  make_repo "$ROOT/"$'caf\xc3\xa9 \xff \xe2\x82 \xed\xa0\x80 \xf0\x9f\x98\x80'
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  bad=$'\xef\xbf\xbd'
  [[ "$output" == *$'/caf\xc3\xa9 '"$bad $bad$bad $bad$bad$bad "$'\xf0\x9f\x98\x80"'* ]]
}

# --- Options ---

@test "--depth limits the search and the default has no limit" {
  make_repo "$ROOT/one"
  make_repo "$ROOT/a/b/three"
  run bash "$BIN" --json "$ROOT"
  [ "$(json length)" = 2 ]
  run bash "$BIN" --json --depth 1 "$ROOT"
  [ "$(json length)" = 1 ]
  run bash "$BIN" "$ROOT" --json --depth 08
  [ "$(json length)" = 2 ]
  run bash "$BIN" --json --depth 0 "$ROOT/one"
  [ "$(json length)" = 1 ]
}

@test "a folder without repos gives an empty report" {
  run bash "$BIN" --json "$ROOT"
  [ "$status" -eq 0 ]
  [ "$output" = "[]" ]
  run bash "$BIN" "$ROOT"
  [ "${#lines[@]}" -eq 1 ]
}

@test "a folder whose name starts with a dash is accepted after --" {
  make_repo "$ROOT/-odd/repo"
  cd "$ROOT"
  run bash "$BATS_TEST_DIRNAME/../bin/bash-git-fleet-status" --json -- -odd
  [ "$status" -eq 0 ]
  [ "$(json 0.path)" = '"./-odd/repo"' ]
}

@test "wrong arguments exit 2 and explain why" {
  for arguments in "" "--wat $ROOT" "--depth" "--depth -1 $ROOT" "--depth x $ROOT" "$ROOT $ROOT"; do
    # Splitting is wanted: each entry is a whole argument list.
    read -ra words <<< "$arguments"
    run --separate-stderr bash "$BIN" "${words[@]}"
    [ "$status" -eq 2 ]
    [ -z "$output" ]
    [[ "$stderr" == "bash-git-fleet-status: "*"Usage:"* ]]
  done
}

@test "--help prints the usage and exits 0" {
  run --separate-stderr bash "$BIN" --help
  [ "$status" -eq 0 ]
  [[ "$output" == "Usage: bash-git-fleet-status [--json] [--depth N] FOLDER"* ]]
  [ -z "$stderr" ]
}

@test "an unsearchable folder gives exit code 1" {
  make_repo "$ROOT/repo"
  mkdir "$ROOT/closed"
  chmod 000 "$ROOT/closed"
  if ls "$ROOT/closed" > /dev/null 2>&1; then
    skip "this user or file system ignores folder permissions"
  fi
  run --separate-stderr bash "$BIN" --json "$ROOT"
  chmod 700 "$ROOT/closed"
  [ "$status" -eq 1 ]
  [ "$(json length)" = 1 ]
  [[ "$stderr" == *"the report is incomplete"* ]]
}
