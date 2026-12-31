# Security

## What the tool does

- It writes nothing in the scanned folders. A test compares the SHA-256 of every
  file, `.git` included, before and after a report.
- It sets `GIT_OPTIONAL_LOCKS=0` so `git status` cannot refresh or rewrite the
  index, and `GIT_NO_LAZY_FETCH=1` so a partial clone does not download missing
  objects.
- It never contacts a remote and never downloads objects.
- It does not run the program named in `core.fsmonitor`, the clean filters that a
  repository's own configuration defines, or a signature checker
  (`log.showSignature`). A repository whose filter name contains `=` cannot be
  read safely and is reported with an error. Git does not enter submodules while
  it reads the repository around them.
- It clears inherited git path variables such as `GIT_DIR` and `GIT_WORK_TREE`,
  so an environment set by a git hook does not redirect the report.
- Paths are never evaluated as code. Control characters are escaped in JSON and
  hidden in the table, so a folder name cannot send commands to the terminal.
  Bytes that are not valid UTF-8 are replaced when producing JSON.
- A damaged `.git` is reported as an error for that repository; the tool does
  not silently continue with the repository around it.

## What it trusts

- **Your own git configuration.** Filters in your global or system configuration,
  such as Git LFS, still run on changed files.
- **Git itself.** The settings above are the known ways in which these git
  commands run a program named by a repository. Still avoid scanning a `.git`
  folder that came from someone you do not trust, for example inside a downloaded
  archive. Git's own `safe.directory` check stays active: a repository owned by
  another user is reported with an error.
- **`git`, `find` and `sort` on your `PATH`.** They are executed as
  found. The report is incomplete and the command exits 1 if a folder cannot be
  searched.
- **The file system's permission checks.** An unreadable folder produces exit
  code 1 and a message that the report is incomplete.

## What the report reveals

Paths, git's error messages, and the repository state values described in the
README. Error messages can include paths and names of settings. The report
contains no file contents, commit contents or remote data. The table hides
control characters; JSON contains escaped control characters and replaces bytes
that are not valid UTF-8.
