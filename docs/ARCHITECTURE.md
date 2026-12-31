# Architecture

One Bash script, `bin/bash-git-fleet-status`, with no helper files.

## Flow

1. Read the options and check that the folder exists.
2. Clear the variables that would point git at another repository, such as
   `GIT_DIR`, which git sets while it runs a hook.
3. `find` lists every `.git` file or folder, without entering it. The list is
   separated by null bytes and sorted, so any path works and two reports of the
   same folder can be compared.
4. For each repository, ask git for its state and print one row or JSON object.

## Decisions

- **One `git status` per repository.** `--porcelain=v2 --branch --ahead-behind`
  gives the changes, the upstream and the ahead count in one call. It lists the
  same changes as `git status --porcelain`.
- **Really read-only.** A plain `git status` may refresh and rewrite the index.
  `GIT_OPTIONAL_LOCKS=0` prevents that, and `GIT_NO_LAZY_FETCH=1` keeps a partial
  clone from downloading objects.
- **The real git folder.** `git rev-parse --absolute-git-dir` finds it, because
  `.git` is a file in linked worktrees and submodules. `index.lock` is looked up
  there.
- **A damaged `.git` is an error.** Git would silently continue with the
  repository around it. The script checks that git answers for the folder that
  was asked about.
- **Unknown is not zero.** A value that could not be read is `?` in the table and
  `null` in JSON, together with git's message.
- **Old locks only.** An `index.lock` is reported after 10 minutes; a newer one
  is normal while git works.

## Cost

Repositories are read one after another, with a few git processes for each. Only
 the list of paths and one repository's state are held in memory.
