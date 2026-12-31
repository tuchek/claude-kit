---
name: build
description: Carries out a plan approved through /implement. Launches the implementers, merges their parts, reviews the work and ships it through /open-pr. Called by /implement after approval and again each time an implementer reports, or by the user to continue an approved plan in a new session. Not for compiling a project.
argument-hint: "[plan path]"
user-invocable: true
effort: high
---

# Build an Approved Plan

The argument is the plan's path. With none, take the plan approved in this conversation; in a new session, the one whose `Branch:` line names the checked-out branch (``grep -lE '^Branch: `?<branch>`?( |$)' ~/.claude/plans/*.md`` finds it), otherwise the newest file in `~/.claude/plans/` that names this repo, and say which one you took. A plan the user never approved goes back to `/implement`.

**When an implementer's report starts a new turn, call this skill again with the same argument before you act on the report.** The `effort` above lasts for one turn; without the call, the merge and the review run at the session's effort. A repeat call with the same argument adds no second copy of this text.

## Pick Up Where the Work Is

Read the plan. Its `Branch:` line names the feature branch, and its `## Status` section, when it has one, says what is done, who is running and what comes next; where git says otherwise, git is right. Take the first row that fits:

| State | Do |
|---|---|
| The branch has a PR, nothing is running and every commit is pushed | step 6 |
| The plan has no `Branch:` line, or that branch does not exist | step 1 |
| A report stopped on a question or an error | settle it (end of step 1), then take the next row that fits |
| An implementer of this session is still running | finish the backend work (step 2), then end the turn: its report starts the next one |
| Every parallel part has reported and a part branch is not merged yet | step 3 |
| A stage is done and the plan has another | look over its commits, then launch the next stage (step 1) |
| The scope is implemented | step 4 |

Implementers live in the session that launched them. In a new session none is running: compare the branch's commits with the plan and launch a fresh `implementer` for what is missing.

## Keep the Status on Disk

The plan's `## Status` section, right under the `Branch:` line, is what a compaction, a `/clear` or a crash cannot take away. Rewrite it whenever the state changes (implementers launched, a report in, parts merged, the PR open), in the same message as the step's other calls. There is only ever one, and it says how things stand, not what happened: what is done, with commits, PRs and checks; who is running, with agent id, branch and worktree; deviations and questions still to weigh; what the user decided since the approval; what comes next; what took work to find and is neither in the plan nor in the code; and, under **After the merge**, the TODO lines and memory notes owed.

## Project Contract

As in `/implement`: the integration branch from "PRs target `<branch>`" in the project `CLAUDE.md` (if absent, `development` when that branch exists, otherwise the remote default, `git symbolic-ref refs/remotes/origin/HEAD`), and the backend repo named under "Backend", if any.

## 1. Start

The implementers launch first; the backend work (step 2) happens while they run.

1. Branch off the integration branch with the type prefix (`feature/`, `fix/`, `chore/`, `refactor/`), and write it under the plan's opening lines as a line of its own, `Branch: <name>`, correcting one the plan already has: a later call finds the work by it.
2. **Without parallel parts**: launch the `implementer` agent with the plan file path, the branch, the integration branch and the scope: the repo and the part of the plan it implements (one launch per repo). Pass the line's effort as the Agent tool's `effort` on every launch, and `model: "opus"` when the line says Opus. Stages launch one at a time, each a new `implementer` with its own line, once the stage before it has reported and you have looked over its commits.
3. **With parallel parts**: when the parts build against each other's code, first write the skeleton yourself from the plan's Contract. In Swift that is every planned new file as a stub carrying the contract's signatures (bodies that compile, `fatalError("skeleton")` where a value is needed), the mock service complete, Package.swift `sources:` updated and `swift build` green, in one commit `feat: skeleton for <feature>`. In Kotlin or TypeScript the same: stubs that compile (`TODO("skeleton")`, `throw new Error("skeleton")`) and a green `assembleDebug` or `tsc --noEmit`. Parts that share only names, like the sections of one page, need no skeleton. Then give each part a tree and a branch off the feature branch:

   ```bash
   git worktree add .claude/worktrees/wt-<part> -b <feature-branch>-<part> <feature-branch>
   ```

   `.claude/worktrees/` is excluded through `.git/info/exclude`. A tree left by an abandoned run blocks the command: `git worktree remove` it first, and ask the user when it refuses (uncommitted work). Make the trees this way rather than with the Agent tool's `isolation: "worktree"`: that tree starts from the remote default branch, not from your feature branch and its skeleton, and `/post-merge` removes trees by these names and leaves the Agent tool's own alone. The trees and part branches live until the PR merges, and `/post-merge` removes them with their DerivedData. A new tree holds only tracked files: before launching, install what the build needs in it (`npm ci`) and copy the ignored local config it reads (`.env.local`, Android's `local.properties` unless `ANDROID_HOME` is set). Launch every part in one message so they run concurrently, each with the plan path, its worktree path as the repo, its branch, the feature branch as its base and its files or regions, with its own effort and model passed as in 2.

Once they are launched, write the Status section and, in the same message, run `~/.claude/skills/handoff/state.sh "${CLAUDE_SESSION_ID}"`. When it shows more than about 300k tokens, end the turn by giving that size and advising the user to type `/compact` now, with nothing after it: the implementers keep running, their reports arrive in this session, and the merge, the review and the PR are still ahead.

Answer an implementer's open questions with `SendMessage` to the same agent; stop and ask the user only when the decision is theirs.

## 2. Backend (when applicable), While the Implementers Run

In the backend repo:

1. Branch off its integration branch with the same type prefix
2. Create migrations with its migration skill (`/new-migration`, which the kit's backend sheet installs), which applies them to the live database and verifies with `supabase migration list`
3. Update its API contracts in the same PR
4. `gh pr create --base <its integration branch>`

Do not wait for the merge. The client PR body opens with `**Prerequisite:** <backend repo> #N`, the line `/merge-it` reads to merge both in order. If writing the SQL changes the contract the plan gave the implementers (an RPC's name, arguments or columns), send the change to the implementer that owns the live service with `SendMessage`.

## 3. Merge and Verify (parallel parts only)

When every part has reported, in the main checkout on the feature branch:

```bash
git merge --no-edit <feature-branch>-<part> && git merge --no-edit <feature-branch>-<other part>
```

Disjoint file lists merge clean, and a conflict there means the plan's split was wrong. Parts that own regions of one file can conflict where the regions meet. Resolve either by hand, then add the wiring the plan left to you. Run the project's build and tests on the merged tree: each part verified itself alone, and this is the first build of their work together. Fix a small integration gap directly and commit it; a larger one goes where step 4 sends a fix, and you merge the new commits and build again. When the plan has another stage, launch it from the merged branch (step 1). Leave the trees and part branches in place: a fix in steps 4 and 5 can still go back to the part that owns the file, and `/post-merge` removes them after the merge.

## 4. Review

Review `git diff <integration branch>...HEAD` against the plan and `.claude/rules`, and weigh every report's deviations. Name the deviations you keep in the PR summary.

Where a fix goes:

- **Small**: make it yourself and commit it.
- **Larger, in what an implementer just built**: back to that implementer with `SendMessage`, then review its new commits. Check its size first: the notification that it stopped reports `subagent_tokens`, and past about 300k a fresh `implementer` is cheaper, briefed with the plan path, the branch, the findings and the files, at the same model and effort.
- **Work that needs its own plan**, even on the same code: a fresh implementer.

A resumed agent re-reads everything it has seen on every step, and re-caches all of it once it has sat idle for a few minutes, so a second round on a large agent is the most expensive way to make a change.

When the task is a tracker package, tick its items in the tracker on this branch and commit `docs: tick off <package>`; `/post-merge` reads the tracker to name the next package.

## 5. Ship

Invoke `/open-pr` rather than running its steps by hand: the skill is the checklist. When the branch already has an open PR, run the project's lint, build and tests instead, push the new commits and bring the PR body up to date.

## 6. Report

Tell the user the PR is ready with the URL.
