---
name: release
description: Use when preparing a release — promoting the integration branch to main, cutting a version, or starting the distribution process
user_invocable: true
---

# Release Workflow

[kit: iOS-flavored release flow — adapt the version source (step 1), test suite (step 3), and distribution checklist (step 8) for other stacks]

Promotes `{{DEFAULT_BRANCH}}` to `main` with all release gates enforced. Stop and report at the first failed gate.

## 1. Pre-Flight

- Run `git branch --show-current` — must be on `{{DEFAULT_BRANCH}}`.
- Run `git status --short` — working tree must be clean.
- Run `git fetch && git status` — must be in sync with `origin/{{DEFAULT_BRANCH}}`.
- Determine the target version: read `MARKETING_VERSION` from `{{PROJECT_NAME}}.xcodeproj/project.pbxproj` and confirm it with the user (this is the version being released).

## 2. TODO Gate

No open critical or high-priority items may ship:

```bash
grep -rn "TODO(0)\|TODO(1)" {{SRC_DIR}}/ {{TEST_DIR}}/
grep -n "P0\|TODO(0)\|TODO(1)" {{TODO_PATH}}
```

For the shared TODO, only items in this project's section block the release. If any blocking item exists, stop and list them — the release cannot proceed until they are resolved or explicitly deferred by the user.

## 3. Full Test Suite

- Run the test command from CLAUDE.md — all tests must pass.
- [kit: iOS dual-runner projects] Also run the simulator suite (includes SwiftUI-only tests) via the fallback test command in CLAUDE.md.
- Any failure stops the release.

## 4. Full Audit Suite

[kit: iOS — Axiom] Launch the `axiom:health-check` agent (orchestrates all auditors project-wide). Fix valid findings, verify fixes with lint + build + test, and `/add-todo` anything deferred. Check `.claude/rules/` for known false positives before acting on findings.

## 5. Docs & Changelog

- Verify product/overview docs reflect the current feature set and completion state.
- Verify the shared TODO's section for this project reflects current state.
- In `CHANGELOG.md`, move the `## [Unreleased]` content to a new `## [X.Y.Z] - YYYY-MM-DD` heading (today's date), leaving an empty `[Unreleased]` section on top.
- Commit as `chore: prepare release X.Y.Z` and push.

## 6. PR to main

```bash
gh pr create --base main --title "release: X.Y.Z" --body "..."
```

Body: changelog excerpt for this version + confirmation that all gates passed (tests, audits, TODO gate). **The user reviews and merges this PR — do not self-merge.**

## 7. Tag (after merge)

Once the user has merged:

```bash
git checkout main && git pull
git tag vX.Y.Z
git push origin vX.Y.Z
git checkout {{DEFAULT_BRANCH}}
```

## 8. Distribution Checklist

[kit: iOS/TestFlight version — replace with the stack's deploy steps]

Print this checklist for the user (manual Xcode steps, not automated):

1. Open Xcode on `main`, select Production configuration
2. Product → Archive
3. Distribute to App Store Connect
4. Add internal testers, then external beta group
5. Monitor crash reports via Xcode Organizer

Then report: version released, tag pushed, PR link, and remind that `{{DEFAULT_BRANCH}}` continues as the integration branch.
