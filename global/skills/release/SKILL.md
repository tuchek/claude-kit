---
name: release
description: Use when preparing a release, promoting the integration branch to main, cutting a version, or starting the distribution process
user-invocable: true
---

# Release Workflow

This skill is user-level and runs in any project. Promotes the integration branch to `main` with all release gates enforced. Stop and report at the first failed gate.

## Project Contract

Find the project's release flow before anything else, and stop at the first case that holds:

1. **`.claude/release.md` exists**: read it in full, then carry on below with step 1.
2. **No `.claude/release.md`, but `.claude/skills/release/SKILL.md` exists** (a project from an older install, or one that ships its own way): read that file and follow it as the whole release flow. It replaces everything below this section: run none of the steps below, and do not run any of them after it.
3. **Neither exists**: stop and say the project has no release flow.

With a `.claude/release.md`, these hold for every step:

- **Integration branch**: the branch in "PRs target `<branch>`" in the project `CLAUDE.md`. If absent: `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`). Below, `<integration>` stands for it.
- **TODO path**: the path in the TODO line of the project `CLAUDE.md` ("lives at `<path>`"), relative to the repo root. Below, `<TODO path>` stands for it.
- **Project sections**: the file's sections are named after the steps they belong to (`## Audit (step 4)`). Steps 1, 2, 4 and 8 run their section. Step 4 is its section and nothing else: with no section it does not apply, so skip it and keep the numbers. Steps 1, 2 and 8 have text of their own, which runs in every project: a missing section only takes away what the project would add.

If a statement this skill needs is missing, stop and tell the user which line to add to `CLAUDE.md`.

## 1. Pre-Flight

- Run `git branch --show-current`: must be on `<integration>`.
- Run `git status --short`: working tree must be clean.
- Run `git fetch && git status`: must be in sync with `origin/<integration>`.
- Determine the target version and confirm it with the user. That is the version being released. The `Version (step 1)` section says where the version lives and how it is raised.

## 2. TODO Gate

No open critical or high-priority items may ship. Run the source-folder command in the `TODO gate (step 2)` section, then check the shared TODO:

```bash
grep -n "P0\|TODO(0)\|TODO(1)" <TODO path>
```

For the shared TODO, only open items (`- [ ]`) in this project's section block the release: the `P0` heading itself always matches and is not one. If any blocking item exists, stop and list them. The release cannot proceed until they are resolved or explicitly deferred by the user.

## 3. Full Test Suite

- Run every test command in CLAUDE.md, the slow suites included (simulator, end-to-end, instrumented). All tests must pass.
- Any failure stops the release.

## 4. Full Audit Suite

Run the `Audit (step 4)` section.

Fix valid findings, verify fixes with lint + build + test, and `/add-todo` anything deferred. Check `.claude/rules/` for known false positives before acting on findings.

## 5. Docs & Changelog

- Verify product/overview docs reflect the current feature set and completion state.
- Verify the shared TODO's section for this project reflects current state.
- In `CHANGELOG.md`, move the `## [Unreleased]` content to a new `## [X.Y.Z] - YYYY-MM-DD` heading (today's date), leaving an empty `[Unreleased]` section on top.
- Write the version where step 1 says it is set, when the `Version (step 1)` section names a command to run or a file to edit.
- Commit as `chore: prepare release X.Y.Z` and push.

## 6. PR to main

```bash
gh pr create --base main --title "release: X.Y.Z" --body "..."
```

Body: changelog excerpt for this version plus confirmation that all gates passed (tests, audits, TODO gate). **The user reviews and merges this PR. Do not self-merge.**

## 7. Tag (after merge)

Once the user has merged:

```bash
git checkout main && git pull
git tag vX.Y.Z
git push origin vX.Y.Z
git checkout <integration>
```

## 8. Distribution Checklist

Run the `Distribution (step 8)` section.

Then report: version released, tag pushed, PR link, and remind that `<integration>` continues as the integration branch.
