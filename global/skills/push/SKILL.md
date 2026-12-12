---
name: push
description: Use when the user asks to push, commit, or save current uncommitted changes without the full PR pipeline
user-invocable: true
---

# Push Changes

Commit current working-tree changes in small logical commits and push. This is the lightweight path; for shipping a feature branch use `/open-pr` instead.

## Project Contract

This skill is user-level and runs in any project. The integration branch is the one named in the project `CLAUDE.md` ("PRs target `<branch>`"); if absent, `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).

## 1. Guard

- `git branch --show-current` and `git status --short`
- If nothing to commit and nothing unpushed, report "clean and up to date" and stop
- **On `main` while a `development` branch exists**: stop. `main` is release-only there.
- **On the integration branch**: only docs and meta may go direct (`*.md`, `memory/`, `agent_docs/`, `.claude/`, `.gitignore`). If anything else is modified (source, tests, assets, config of the app itself), stop and tell the user it needs a branch + `/open-pr`.

## 2. Group into Logical Commits

- Review `git diff` and untracked files
- Group by logical unit (per global commit rules), e.g. docs update separate from config change; memory files as their own `chore: memory` commit
- Conventional commit messages matching the change type (`feat:`, `fix:`, `chore:`, `refactor:`, `docs:`)
- No Claude attribution, no Co-Authored-By
- Most pushes are 1-2 commits; don't over-split trivial changes

## 3. Push

- `git push` (or `git push -u origin HEAD` if the branch has no upstream)
- Report: commits created (one line each) and the branch pushed
