---
name: merge-it
description: Merge the current branch's PR (squash) after its prerequisite PRs, promote the integration branch where the project asks for it, and run post-merge cleanup
user-invocable: true
effort: high
---

# Merge & Post-Merge

## Project Contract

This skill is user-level and runs in any project. Read from the project `CLAUDE.md`:

- **Integration branch**: the branch in "PRs target `<branch>`"; if absent, `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).
- **Promotion**: the line "Promote after merge: `<from>` to `<to>`", when the project has one. A repo without the line is never promoted.

Sibling repos share this repo's GitHub owner (`gh repo view --json owner --jq .owner.login`; `<owner>` below), and a sibling's checkout is the folder `../<repo>`.

## 1. Find the PR

Run `gh pr view --json number,title,state,baseRefName,mergeable,body`. If no PR exists or it is not open, stop and report.

## 2. Guard

If `baseRefName` is `main` and a `development` branch exists, stop: release PRs are reviewed and merged by the user (`/release`). Step 6's promotion is the one exception.

## 3. Prerequisites

The body's `**Prerequisite:**` lines name sibling PRs as `<repo> #N`. Merge them before this PR: the backend repo the project `CLAUDE.md` names first, then the others in the order the body lists them:

1. `gh pr view N -R <owner>/<repo> --json state,baseRefName`: skip a `MERGED` one.
2. `gh pr merge N -R <owner>/<repo> --squash --delete-branch`
3. Sync its checkout, when `../<repo>` exists: `git -C ../<repo> fetch --prune`, `git -C ../<repo> checkout <baseRefName>`, `git -C ../<repo> pull`. Skip a checkout with uncommitted changes and say so.

If a prerequisite is closed unmerged or its merge fails, stop and report; this repo's PR stays open.

## 4. Resolve Conflicts

If `mergeable` is `CONFLICTING`: `git merge origin/<integration branch>`, resolve the conflicts (for `CHANGELOG.md`, keep both sides' lines under `## [Unreleased]`), run the project's test command, push, and re-check `mergeable`.

## 5. Merge

```bash
gh pr merge --squash --delete-branch
```

If the merge fails, stop and report the error.

## 6. Promote

For this repo and for each prerequisite merged in step 3, read the Promotion line of its `CLAUDE.md` (`../<repo>/CLAUDE.md` for a prerequisite). A prerequisite with no checkout beside this repo is not promoted: say so in the report. Where there is a line, promote `<from>` to `<to>`:

1. List what `<to>` lacks: `gh api repos/<owner>/<repo>/compare/<to>...<from> --jq '.commits[].commit.message | split("\n")[0]'`
2. `gh pr create -R <owner>/<repo> --base <to> --head <from> --title "Merge <from> into <to>"` with a body naming the PRs it promotes (the `(#N)` subjects), their prerequisites from each PR's body, and the other commits it carries (memory).
3. `gh pr merge <number> -R <owner>/<repo> --merge`. Never pass `--delete-branch`: it would delete `<from>`.

## 7. Post-Merge

Invoke the `/post-merge` skill.
