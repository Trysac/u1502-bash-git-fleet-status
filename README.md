# bash-git-fleet-status

Reports the state of every git repository under a folder: uncommitted changes,
commits not yet pushed to the current branch's upstream, branches without an
upstream, stash entries, and an `index.lock` file left behind. The output is a
table or JSON. The command only reads; it does not fetch, pull, push or modify
repositories.

## Install

Requires Bash 4.4 or newer, `git` 2.26 or newer, and the GNU versions of `find`
and `sort` (present on Linux and in Git for Windows).

```bash
git clone https://github.com/Trysac/u1502-bash-git-fleet-status.git
install -D u1502-bash-git-fleet-status/bin/bash-git-fleet-status ~/.local/bin/bash-git-fleet-status
```

`~/.local/bin` must be on your `PATH`.

## Use

```
bash-git-fleet-status [--json] [--depth N] FOLDER
```

| Option | Meaning |
|---|---|
| `FOLDER` | Where to search. Its subfolders are searched too, without following symbolic links. |
| `--json` | Print a JSON array instead of a table. |
| `--depth N` | Search at most N folders below `FOLDER`; `0` looks at `FOLDER` only. No limit by default. |
| `--` | End of the options, for a folder whose name starts with `-`. |
| `--help` | Print the usage and exit 0. |

```console
$ bash bin/bash-git-fleet-status projects
DIRTY  UNPUSHED     STASH      LOCK        PATH
dirty  ahead=3      -          -           projects/api
-      -            -          -           projects/docs
-      no-upstream  stash=1    -           projects/idea nueva
```

| Column | Values |
|---|---|
| `DIRTY` | `dirty` when `git status --porcelain` would list something, untracked files included. |
| `UNPUSHED` | `ahead=3` for three commits the upstream branch does not have, or `no-upstream`. |
| `STASH` | `stash=1` for one stash entry. |
| `LOCK` | `index.lock` when that file is more than 10 minutes old. A newer one may belong to a running git command. |
| `PATH` | The repository. Control characters are shown as `?`; use `--json` for the exact path. |

`-` means nothing to report and `?` means it could not be read. In that case the
row ends with git's own message, as in `[error: ...]`.

`UNPUSHED` compares with the last state you fetched, because the tool never
contacts a remote. A detached HEAD and a branch whose upstream was deleted are
reported as `no-upstream`.

### JSON

The output is a JSON array with one object per repository, sorted by path. Each
object has `path`, `dirty`, `ahead`, `no_upstream`, `stash_count`,
`stale_lock` and `error`. `ahead` is `null` when there is no upstream. Every
value that could not be read is `null`, and `error` then holds the reason. Bytes
in a path that are not valid UTF-8 are replaced, so that the output is always
valid JSON. For example, one entry has the shape
`{"path":"projects/api","dirty":true,"ahead":3,"no_upstream":false,"stash_count":0,"stale_lock":false,"error":null}`.

### Exit codes

| Code | Meaning |
|---|---|
| 0 | The report is complete. It may include repositories with an `error`. |
| 1 | Some folders could not be searched, or Bash or git cannot be used. |
| 2 | Wrong arguments, or `FOLDER` is not a folder. |

## Limits

- Bare repositories are not listed: they have no working tree.
- Linked worktrees and submodules are listed as repositories of their own.
  Uncommitted changes inside a submodule appear only in the submodule's row.
- Filters that a repository defines in its own configuration are not run. A file
  that such a filter would turn back into its committed form can count as dirty.
- Only the current branch is compared with its upstream.
- The tool never contacts a remote; `ahead` is relative to the last fetch.
- Prefer folders you trust. What the tool blocks, and what it trusts, is in
  [docs/SECURITY.md](docs/SECURITY.md).

## Development

`make ci` runs every check: shellcheck and the bats tests. See
[docs/TESTING.md](docs/TESTING.md) and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## License

[MIT](LICENSE)
