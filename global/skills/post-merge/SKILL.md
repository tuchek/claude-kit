---
name: post-merge
description: Post-merge cleanup: sync the integration branch, prune the TODO, update memory, name what's next
user_invocable: true
---

# Post-Merge Workflow

Run after a PR has merged. CHANGELOG and doc updates were made inside the PR by `/open-pr`; this skill does not touch them.

## Project Contract

This skill is user-level and runs in any project. Read from the project `CLAUDE.md`:

- **Integration branch**: "PRs target `<branch>`"; if absent, `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).
- **TODO**: the path and platform section named in the TODO line.

## 1. Sync

```bash
git fetch --prune
git checkout <integration branch>
git pull
```

## 2. Prune the TODO

- In this project's platform section of the TODO file, delete the lines the merged PR completed (use the PR body and commits to decide). Never leave `[x]` checkboxes; completed work lives in git history and `CHANGELOG.md`.
- Delete subsections left with no open items; no empty headers, no "all completed" notes.
- Add follow-ups discovered during the work, under a `####` subsection with a priority, matching the existing style.
- If the TODO file lives outside the repo, there is nothing to commit.

## 3. Memory

If the repo has `memory/MEMORY.md`: update the `latestPR` entry (one line to a short paragraph: what merged, PR number, anything a fresh session needs to know) and fix any memory file the PR invalidated. When the repo has `agent_docs/device-checks.md`, file each item of the merged PR's Test Plan there instead of listing it in `latestPR`: under the group whose setup it needs (the file's header names them), ending in `(#N)`. When an open item already covers it, add `#N` to that item instead. Nothing when the Test Plan is empty. Commit both as `chore: memory after <branch> merge` and push. This is the only commit post-merge makes; skip it when nothing changed.

## 4. Report and Hand Off

Print what merged, what was pruned or recorded, and the state of the integration branch. Then name the next item instead of asking:

- **Tracker package**: when the merged PR names or edits a tracker (sections of `- [ ]` packages), its first package with open items in the tracker's **Order**, as `/implement <package> from <tracker>`.
- **Otherwise** the item `/next` would pick (its step 1), as `/next`.

End with one line: `/clear` is safe now, because the tracker, the TODO and `latestPR` hold the state.
