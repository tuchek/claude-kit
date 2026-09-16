---
name: merge-it
description: Merge the current branch's PR (squash) and run post-merge cleanup
user_invocable: true
---

# Merge & Post-Merge

## Project Contract

This skill is user-level and runs in any project. The integration branch is the one named in the project `CLAUDE.md` ("PRs target `<branch>`"); if absent, `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).

## 1. Find the PR

Run `gh pr view --json number,title,state,baseRefName,mergeable`. If no PR exists or it is not open, stop and report.

## 2. Guard

If `baseRefName` is `main` and a `development` branch exists, stop: release PRs are reviewed and merged by the user (`/release`).

## 3. Resolve Conflicts

If `mergeable` is `CONFLICTING`: `git merge origin/<integration branch>`, resolve the conflicts (for `CHANGELOG.md`, keep both sides' lines under `## [Unreleased]`), run the project's test command, push, and re-check `mergeable`.

## 4. Merge

```bash
gh pr merge --squash --delete-branch
```

If the merge fails, stop and report the error.

## 5. Post-Merge

Invoke the `/post-merge` skill.
