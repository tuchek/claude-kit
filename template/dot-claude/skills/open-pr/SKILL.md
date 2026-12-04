---
name: open-pr
description: Use when a branch is ready to ship and needs the full pre-PR quality pipeline before review
user-invocable: true
effort: high
---

# Open PR Workflow

Run these steps in order. Stop and report if any step fails. [kit: say here what this project's steps add or drop, or delete this marker: an argument a step takes (iOS: "Argument: `--sim` adds a simulator run (step 6c)."), and each deleted step ("The step numbers match the kit's `/open-pr`, so there is no step 5 (no localization in this project).").]

## 1. Pre-Flight

- Run `git branch --show-current`. If the current branch is `{{DEFAULT_BRANCH}}` or `main`, stop: never open a PR from an integration branch. Report and ask the user to branch first.
- Run `git status --short`. If there are uncommitted changes, commit them now, grouped by logical unit with conventional messages (the `/push` grouping rules); memory files, when the repo holds any, go in their own `chore: memory` commit. Do not ask.
- Run `git log {{DEFAULT_BRANCH}}..HEAD --oneline` to see all commits that will be in this PR. If there are none, stop: nothing to PR.
- **Backend check** [kit: delete this bullet unless there is a companion backend repo at {{BACKEND_REPO}}]: if [kit: the paths in this repo whose change means a schema change, such as the live service layer or the generated database types] changed, verify the matching migration exists in `{{BACKEND_REPO}}/supabase/migrations/` and that `supabase migration list --remote`, run from that repo, shows it applied (without `--remote`, Supabase CLI 3 reads a local stack, not the hosted project). If not, stop and report: client code must not ship ahead of the schema.
[kit: slot open-pr.preflight]

## 2. Lint (changed files only)

[kit: slot open-pr.lint]

Do not expand the PR with unrelated lint fixes.

## 3. Build

[kit: slot open-pr.build]

If the build fails, stop and report the errors.

## 4. Test

[kit: slot open-pr.test]

## 5. Localization

[kit: delete this step, heading included, when the slot below is `none`]

[kit: slot open-pr.localization]

## 6. Review

Each auditor is a fresh subagent context (~10k-token system prompt + file reads), and each review skill adds its own reading to this session. Gate and cap before launching.

### 6a. Triage diff size

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --shortstat
git diff {{DEFAULT_BRANCH}}...HEAD --name-only | wc -l
```

If **changed lines < 100 AND files < 5**, skip what 6b marks as gated and note in the PR body: "Review skipped (small diff: X files, Y lines)." What 6b does not mark as gated still runs.

### 6b. Pick the reviews

[kit: slot open-pr.reviews]

### 6c. Run them

Launch the auditor agents 6b picked, if any, with `run_in_background: true` and `model: "haiku"`. Auditors are read-only grep/read tasks and every finding is verified in step 7 before action; Haiku is a fraction of Sonnet's price with no quality impact behind that gate. If one auditor's findings prove consistently noisy across PRs, bump that one to `sonnet`. They report back automatically when done; do NOT poll, sleep, or check on them.

Run the review skills 6b picked, if any, in this session while the auditors work, then draft the PR title and body (step 9) so the wait is productive.

## 7. Fix Review Findings

Wait for any background auditors to report back. Fix valid findings whose lines are inside this PR's diff. Pre-existing issues in files the PR touched are not this PR's scope: invoke `/add-todo` for each (default P2) so nothing is silently dropped. A finding is a false positive if `.claude/rules/` says so; note why it was skipped. Verify every finding before acting on it: automated reviews produce false positives.

Commit fixes as `chore: fix review findings`, then re-run lint, build and test. If nothing ran, or nothing valid was found, this step is a no-op.

## 8. Docs in the PR

[kit: adapt the doc paths and triggers below to this project]

Update the docs that describe what this PR changed, in this branch. Docs never carry test or PR counts:

| Change | Update |
|---|---|
[kit: slot open-pr.docs]
| Build/test commands or tech stack changed | `README.md` and the CLAUDE.md command sections; `.claude/test-commands` when a test command changed |
| A lesson worth keeping | the matching `.claude/rules/*.md` |

Commit as `docs: ...`. Test and PR counts are written only in the `latestPR` line of `memory/MEMORY.md` (by `/post-merge`). [kit: delete that sentence when project memory lives outside the repo]

## 9. Push & Create PR

- Push: `git push -u origin HEAD`
- `gh pr create --base {{DEFAULT_BRANCH}}` with a conventional-commit-style title and this body:
  - **Summary**: 1-3 bullets
  - **Verification**: each check that ran with its result, then what stays unverified. For this stack:
[kit: slot open-pr.verification]
  - **Review Results**: the auditors and reviews run and their outcome, or "skipped (small diff)"
  - **Test Plan**: manual checks for the reviewer only; automated checks belong in Verification

## 10. Changelog

Add one line under `## [Unreleased]` in `CHANGELOG.md`, in the right Keep-a-Changelog category (Added, Changed, Fixed, Removed), at most 140 characters, ending with `(PR #N)`. Commit `docs: changelog for #N` and push.

## 11. Report

Print the PR URL and a one-line summary.
