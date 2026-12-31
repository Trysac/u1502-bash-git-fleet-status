# Project

`bash-git-fleet-status` is a read-only Bash utility for developers who keep many
local git clones and need to know which repositories contain work that is not
committed or not pushed. It scans one folder, finds git repositories below it,
and reports each repository's state as a table or JSON.

## Goals

- Read every non-bare git repository under the given folder, including
  subfolders, without following symbolic links.
- Report dirty working trees, commits ahead of the upstream branch, branches
  without an upstream, stash entries, and `index.lock` files older than 10
  minutes.
- Report repositories that cannot be read instead of skipping them.
- Accept any path, including paths with spaces, accents, quotes and control
  characters; escape paths in JSON and hide control characters in table output.
- Never modify a repository or contact a remote.
- Provide the same facts in a human-readable table and in JSON for scripts.
- Exit with documented codes: 0 when the report is complete, 1 when the search
  is incomplete or a required tool is unavailable, 2 for invalid arguments or a
  missing folder.

## Non-goals

- Fetching, pulling, pushing or fixing repositories.
- Modifying files, refs, the index or configuration.
- Keeping history or settings.
- Reading remote machines.
- Listing bare repositories.
- Comparing branches other than the current branch with its upstream.
