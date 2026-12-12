---
name: merge-it
description: Merge the current branch's PR (squash) after its prerequisite PRs, promote pulse-web, and run post-merge cleanup
user-invocable: true
effort: high
---

# Merge & Post-Merge

## Project Contract

This skill is user-level and runs in any project. The integration branch is the one named in the project `CLAUDE.md` ("PRs target `<branch>`"); if absent, `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).

## 1. Find the PR

Run `gh pr view --json number,title,state,baseRefName,mergeable,body`. If no PR exists or it is not open, stop and report.

## 2. Guard

If `baseRefName` is `main` and a `development` branch exists, stop: release PRs are reviewed and merged by the user (`/release`). Step 6's pulse-web promotion is the one exception.

## 3. Prerequisites

The body's `**Prerequisite:**` lines name sibling PRs as `<repo> #N` (`pulse-backend #48`, `pulse-web #97`). Merge them before this PR, pulse-backend first, then pulse-web:

1. `gh pr view N -R tuchek/<repo> --json state,baseRefName`: skip a `MERGED` one.
2. `gh pr merge N -R tuchek/<repo> --squash --delete-branch`
3. Sync its checkout: `git -C ../<repo> fetch --prune`, `git -C ../<repo> checkout <baseRefName>`, `git -C ../<repo> pull`. Skip a checkout with uncommitted changes and say so.

If a prerequisite is closed unmerged or its merge fails, stop and report; this repo's PR stays open.

## 4. Resolve Conflicts

If `mergeable` is `CONFLICTING`: `git merge origin/<integration branch>`, resolve the conflicts (for `CHANGELOG.md`, keep both sides' lines under `## [Unreleased]`), run the project's test command, push, and re-check `mergeable`.

## 5. Merge

```bash
gh pr merge --squash --delete-branch
```

If the merge fails, stop and report the error.

## 6. Promote pulse-web

After a pulse-web merge (a prerequisite, or this PR in pulse-web), promote `development` to `main` as pulse-web #98 did:

1. List what `main` lacks: `gh api repos/tuchek/pulse-web/compare/main...development --jq '.commits[].commit.message | split("\n")[0]'`
2. `gh pr create -R tuchek/pulse-web --base main --head development --title "Merge development into main"` with a body naming the PRs it promotes (the `(#N)` subjects), their prerequisites from each PR's body, and the other commits it carries (memory).
3. `gh pr merge <number> -R tuchek/pulse-web --merge`. Never pass `--delete-branch`: it would delete `development`.

## 7. Post-Merge

Invoke the `/post-merge` skill.
