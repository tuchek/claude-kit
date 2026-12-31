---
name: post-merge
description: Post-merge cleanup: sync the integration branch, remove the merged work's worktrees, prune the TODO, update memory, name what's next
user-invocable: true
effort: medium
---

# Post-Merge Workflow

Run after a PR has merged. CHANGELOG and doc updates were made inside the PR by `/open-pr`; this skill does not touch them.

## Project Contract

This skill is user-level and runs in any project. Read from the project `CLAUDE.md`:

- **Integration branch**: "PRs target `<branch>`"; if absent, `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).
- **TODO**: the path and platform section named in the TODO line.

The merged work's plan, the file in `~/.claude/plans/` whose `Branch:` line names the merged branch, may list what is owed under **After the merge** in its `## Status` section. Its TODO lines go into step 3 and its memory notes into step 4.

## 1. Sync

```bash
git fetch --prune
git checkout <integration branch>
git pull
```

## 2. Worktrees

The merged work is in the base now, so remove the trees `/build` gave its parts:

1. `git worktree list`. Under `.claude/worktrees/`, take each tree on a branch `<merged branch>-<suffix>`, and each detached `wt-*` an older run left. Leave `agent-*` trees alone: the Agent tool owns them and may be running one in another session.
2. `git worktree remove <path>` for each, never `--force`: a refusal means uncommitted work, so report the tree and leave it.
3. `git branch -D <merged branch>-<suffix>` for each removed tree's branch. `-D`, because a squash merge leaves the part commits unmerged in git's eyes; the squash holds them.
4. `git worktree prune` drops admin entries for trees deleted by hand.
5. Xcode keeps one DerivedData folder per checkout path, outside the repo. Delete each `~/Library/Developer/Xcode/DerivedData/*` whose `info.plist` `WorkspacePath` (`plutil -extract WorkspacePath raw <dir>/info.plist`) lies under this repo's `.claude/worktrees/` and no longer exists, never the main checkout's. Skip this when there is no DerivedData folder. The delete is outside the repo, so the permission check may deny it: then print the `rm -rf` line with the folders for the user to run with `!`.

This step commits nothing.

## 3. Prune the TODO

- In this project's platform section of the TODO file, delete the lines the merged PR completed (use the PR body and commits to decide). Never leave `[x]` checkboxes; completed work lives in git history and `CHANGELOG.md`.
- Delete subsections left with no open items; no empty headers, no "all completed" notes.
- Add follow-ups discovered during the work, under a `####` subsection with a priority, matching the existing style.
- If the TODO file lives outside the repo, there is nothing to commit.

## 4. Memory

If the repo has `memory/MEMORY.md`: update the `latestPR` entry (one line to a short paragraph: what merged, PR number, anything a fresh session needs to know) and fix any memory file the PR invalidated. When the repo has `agent_docs/device-checks.md`, file each item of the merged PR's Test Plan there instead of listing it in `latestPR`: under the group whose setup it needs (the file's header names them), ending in `(#N)`. When an open item already covers it, add `#N` to that item instead. Nothing when the Test Plan is empty. Commit both as `chore: memory after <branch> merge` and push. This is the only commit post-merge makes; skip it when nothing changed.

Whether or not the repo has that file, go through the notes this work added to Claude's memory for the project. When one would hold in any project, propose it in the report as a line for Working Rules in `~/.claude/CLAUDE.md`, and name the note it replaces. Add the line and delete the note only after the user says yes.

## 5. Report and Hand Off

Print what merged, the worktrees removed and the space freed, what was pruned or recorded, and the state of the integration branch. Then name the next item instead of asking:

- **Tracker package**: when the merged PR names or edits a tracker (sections of `- [ ]` packages), its first package with open items in the tracker's **Order**, as `/implement <package> from <tracker>`.
- **Otherwise** the item `/next` would pick (its step 1), as `/next`.

End with one line: `/clear` is safe now, because the tracker, the TODO and `latestPR` hold the state. When step 4 proposed a rule, end with that question instead: the proposal is only in this session.
