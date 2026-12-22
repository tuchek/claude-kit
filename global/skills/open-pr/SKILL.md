---
name: open-pr
description: Use when a branch is ready to ship and needs the full pre-PR quality pipeline before review
user-invocable: true
effort: high
---

# Open PR Workflow

This skill is user-level and runs in any project. The steps and their order are shared; the commands, auditors and checks of a stack live in the project.

## Project Contract

Find the project's pipeline before anything else, and stop at the first case that holds:

1. **`.claude/open-pr.md` exists**: read it in full, then carry on below with step 1.
2. **No `.claude/open-pr.md`, but `.claude/skills/open-pr/SKILL.md` exists** (a project from an older install, or one that ships its own way): read that file and follow it as the whole pipeline. It replaces everything below this section: run none of the steps below, and do not run any of them after it.
3. **Neither exists**: run step 1, then the lint, build and test commands from the project `CLAUDE.md`, then steps 7, 9 and 11, and step 10 only when a `CHANGELOG.md` exists. The `reviewer` is the only agent: step 1 launches it, as 6a and 6c say. A diff the 6a gate skips is reviewed inline against `.claude/rules/` (when the project has it). Say in the PR body that the project has no `.claude/open-pr.md`, so only these checks ran. Run no other step below.

With a `.claude/open-pr.md`, these hold for every step:

- **Integration branch**: the branch in "PRs target `<branch>`" in the project `CLAUDE.md`. If absent: `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`). Below, `<integration>` stands for it.
- **Project sections**: the file's sections are named after the steps they belong to (`## Lint (step 2)`). A step runs its section. Steps 2 to 5 and 6b are their section and nothing else: with no section the step does not apply, so skip it and keep the numbers. Steps 1, 8 and 9 have text of their own, which runs in every project: a missing section only takes away what the project would add.
- **Arguments**: what `/open-pr` is given means what the file's opening paragraph says (an argument a step takes, a step the project drops).

If a statement this skill needs is missing, stop and tell the user which line to add to `CLAUDE.md`.

Run the steps in order. Stop and report if any step fails.

**When a review agent's report starts a new turn, call this skill again with the same arguments before you act on it**, then go on from the step you were at. The `effort` above lasts for one turn, and a repeat call with the same arguments adds no second copy of this text.

## 1. Pre-Flight

- Run `git branch --show-current`. If the current branch is `<integration>` or `main`, stop: never open a PR from an integration branch. Report and ask the user to branch first.
- Run `git status --short`. If there are uncommitted changes, commit them now, grouped by logical unit with conventional messages; memory files, when the repo holds any, go in their own `chore: memory` commit. Do not ask.
- Run `git log <integration>..HEAD --oneline` to see all commits that will be in this PR. If there are none, stop: nothing to PR.
- Run the `Preflight (step 1)` section: its bullets continue this list.
- Do steps 6a and 6b now and launch the `reviewer` and the auditors as 6c says, so that they read while steps 2 to 5 run. An extra that builds or runs the app (iOS `--sim`) waits for step 6. If a step stops the run, stop the agents too.

## 2. Lint (changed files only)

Run the `Lint (step 2)` section.

Do not expand the PR with unrelated lint fixes.

## 3. Build

Run the `Build (step 3)` section.

If the build fails, stop and report the errors.

## 4. Test

Run the `Test (step 4)` section.

## 5. Localization

Run the `Localization (step 5)` section.

## 6. Review

Each auditor is a fresh subagent context (~10k-token system prompt + file reads), and each review skill adds its own reading to this session. Gate and cap before launching. Step 1 has already done 6a and 6b and launched the agents: here, run only what is left, a review skill or an extra.

### 6a. Triage diff size

```bash
git diff <integration>...HEAD --shortstat
git diff <integration>...HEAD --name-only | wc -l
```

If **changed lines < 100 AND files < 5**, skip the `reviewer` and what 6b marks as gated, and note in the PR body: "Review skipped (small diff: X files, Y lines)." What 6b does not mark as gated still runs.

### 6b. Pick the reviews

Run the `Reviews (step 6b)` section: it says which auditors or reviews run for which files, what the diff-size gate skips, and any extra for 6c.

### 6c. Run them

Launch in one message, and do not poll, sleep or check on them:

- The `reviewer` agent, on every diff that passes the 6a gate, unless 6b picked `/code-review`, which does the same job. Pass the repo path, `<integration>`, the plan's path (the one `/build` was called with; in a new session, ``grep -lE '^Branch: `?<branch>`?( |$)' ~/.claude/plans/*.md`` finds it), the deviations you accepted and the scratchpad folder. Its file pins model and effort, so pass neither.
- The auditor agents 6b picked, if any, with `model: "haiku"`.

Auditors are read-only grep/read tasks and every finding is verified in step 7 before action; Haiku is a fraction of Sonnet's price with no quality impact behind that gate. If one auditor's findings prove consistently noisy across PRs, bump that one to `sonnet`. Agents report back automatically when done.

Run the review skills 6b picked, if any, in this session while the agents work, then draft the PR title and body (step 9) so the wait is productive.

## 7. Fix Review Findings

Wait for the reviewer and any auditors to report back. Fix valid findings whose lines are inside this PR's diff. Pre-existing issues in files the PR touched are not this PR's scope: invoke `/add-todo` for each (default P2), or list them in the PR body when the project keeps no TODO file, so nothing is silently dropped. A finding is a false positive if `.claude/rules/` says so; note why it was skipped. Verify every finding before acting on it: automated reviews produce false positives.

Commit fixes as `chore: fix review findings`, then re-run lint, build and test. If nothing ran, or nothing valid was found, this step is a no-op.

## 8. Docs in the PR

Update the docs that describe what this PR changed, in this branch. Docs never carry test or PR counts. The `Docs (step 8)` section has a table of changes and the docs each one updates. Two changes apply to every project:

- Build or test commands, or the tech stack, changed: `README.md`, the CLAUDE.md command sections, and `.claude/open-pr.md` when it names a command that changed
- A lesson worth keeping: the matching `.claude/rules/*.md`

Commit as `docs: ...`. When the repo holds `memory/MEMORY.md`, test and PR counts are written only in its `latestPR` line (by `/post-merge`).

## 9. Push & Create PR

- Push: `git push -u origin HEAD`
- `gh pr create --base <integration>` with a conventional-commit-style title and this body:
  - **Summary**: 1-3 bullets
  - **Verification**: each check that ran with its result, then what stays unverified. The `Verification (step 9)` section lists the checks for this stack: write each of its bullets as a sub-bullet here, with its result
  - **Review Results**: the reviewer, auditors and reviews that ran and their outcome, or "skipped (small diff)"
  - **Test Plan**: manual checks for the reviewer only; automated checks belong in Verification

## 10. Changelog

Add one line under `## [Unreleased]` in `CHANGELOG.md`, in the right Keep-a-Changelog category (Added, Changed, Fixed, Removed), at most 140 characters, ending with `(PR #N)`. Commit `docs: changelog for #N` and push.

## 11. Report

Print the PR URL and a one-line summary.
