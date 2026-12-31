# Read-only Git status report across repositories

Status: accepted (2026-12-30)

## Context

People with many local repositories need to see which ones hold uncommitted or
unpushed work. A tool that also changes repositories would be risky to run on all
of them at once.

## Decision

One Bash script that only reads. It turns off git's optional index refresh, never
contacts a remote, and reports a repository it cannot read instead of skipping it.

## Consequences

- It can run while other git commands are working.
- The ahead count is only as recent as the last fetch.
- Reading many repositories takes a few git processes for each.
