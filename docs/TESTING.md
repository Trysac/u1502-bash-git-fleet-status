# Testing

`make ci` runs shellcheck and then the bats tests in
`tests/bash-git-fleet-status.bats`. The shellcheck test invokes
`shellcheck --severity=style bin/bash-git-fleet-status` and requires no output.

Each test builds real git repositories in its own temporary folder and removes
them afterwards. The suite sets `GIT_CONFIG_NOSYSTEM=1` and points
`GIT_CONFIG_GLOBAL` at a temporary file, so the developer's git settings are not
used. JSON is parsed with Python 3 when available, otherwise with Node.js.

The tests in `tests/bash-git-fleet-status.bats` cover:

- paths with spaces and accents, including JSON output;
- `dirty` for modified, staged and deleted files, and `ahead=3` for three
  unpushed commits;
- valid JSON as an array with one entry per repository and a fixed path order;
- unchanged SHA-256 hashes for every file, including `.git/index`, after table
  and JSON reports;
- a missing folder exiting 2 with a message on stderr;
- shellcheck reporting nothing;
- a branch without an upstream, a detached HEAD, a deleted upstream, and
  repositories without commits;
- stash entries and old versus new `index.lock` files;
- a linked worktree reported with its own lock;
- a repository that cannot be read being reported while the others are still
  processed, and a damaged `.git` inside another repository;
- safety: `core.fsmonitor`, a signature checker and the filters that a repository
  or its submodule defines are not run, the user's own filters are, an inherited `GIT_DIR`/`GIT_WORK_TREE`
  does not redirect the report, and quotes, backslashes, control characters and
  invalid UTF-8 in a path stay valid in JSON and do not emit escape characters
  in the table;
- `--depth` with a limit, `0`, a leading zero and the default no limit;
- an empty folder, a folder whose name starts with `-` after `--`, wrong
  arguments, `--help`, and an unsearchable folder exiting 1.

Two tests are skipped when the system cannot run them: control characters,
quotes and invalid UTF-8 in a path on Windows, and a folder without read
permission on Windows or when the user or file system ignores folder
permissions.
