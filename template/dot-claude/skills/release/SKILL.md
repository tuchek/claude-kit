---
name: release
description: Use when preparing a release, promoting the integration branch to main, cutting a version, or starting the distribution process
user-invocable: true
---

# Release Workflow

Promotes `{{DEFAULT_BRANCH}}` to `main` with all release gates enforced. Stop and report at the first failed gate.

## 1. Pre-Flight

- Run `git branch --show-current`: must be on `{{DEFAULT_BRANCH}}`.
- Run `git status --short`: working tree must be clean.
- Run `git fetch && git status`: must be in sync with `origin/{{DEFAULT_BRANCH}}`.
- Determine the target version and confirm it with the user. That is the version being released:
[kit: slot release.version]

## 2. TODO Gate

No open critical or high-priority items may ship:

```bash
grep -rn "TODO(0)\|TODO(1)" {{SRC_DIR}}/ {{TEST_DIR}}/
grep -n "P0\|TODO(0)\|TODO(1)" {{TODO_PATH}}
```

For the shared TODO, only open items (`- [ ]`) in this project's section block the release: the `P0` heading itself always matches and is not one. If any blocking item exists, stop and list them. The release cannot proceed until they are resolved or explicitly deferred by the user.

## 3. Full Test Suite

- Run every test command in CLAUDE.md, the slow suites included (simulator, end-to-end, instrumented). All tests must pass.
- Any failure stops the release.

## 4. Full Audit Suite

[kit: slot release.audit]

Fix valid findings, verify fixes with lint + build + test, and `/add-todo` anything deferred. Check `.claude/rules/` for known false positives before acting on findings.

## 5. Docs & Changelog

- Verify product/overview docs reflect the current feature set and completion state.
- Verify the shared TODO's section for this project reflects current state.
- In `CHANGELOG.md`, move the `## [Unreleased]` content to a new `## [X.Y.Z] - YYYY-MM-DD` heading (today's date), leaving an empty `[Unreleased]` section on top.
- Write the version where step 1 says it is set, when step 1 names a command to run or a file to edit.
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
git checkout {{DEFAULT_BRANCH}}
```

## 8. Distribution Checklist

[kit: slot release.distribution]

Then report: version released, tag pushed, PR link, and remind that `{{DEFAULT_BRANCH}}` continues as the integration branch.
