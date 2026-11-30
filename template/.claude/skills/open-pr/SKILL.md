---
name: open-pr
description: Use when a branch is ready to ship and needs the full pre-PR quality pipeline before review
user_invocable: true
effort: high
---

# Open PR Workflow

Run these steps in order. Stop and report if any step fails. Argument: `--sim` adds a simulator run (step 6c).

## 1. Pre-Flight

- Run `git branch --show-current`. If the current branch is `{{DEFAULT_BRANCH}}` or `main`, stop: never open a PR from an integration branch. Report and ask the user to branch first.
- Run `git status --short`. If there are uncommitted changes, commit them now, grouped by logical unit with conventional messages (the `/push` grouping rules); memory files go in their own `chore: memory` commit. Do not ask.
- Run `git log {{DEFAULT_BRANCH}}..HEAD --oneline` to see all commits that will be in this PR. If there are none, stop: nothing to PR.
- **Backend check** [kit: delete unless there is a companion backend repo at {{BACKEND_REPO}}]: if `Pulse/Core/Networking/Live/` changed, verify the matching migration exists in `../pulse-backend/supabase/migrations/` and that `supabase migration list` run from that repo shows it applied.

## 2. Lint (changed files only)

[kit: SwiftLint and SwiftFormat commands below; swap for this stack's linter and formatter ({{LINT_CMD}}), keep "changed files, zero warnings" and the formatter check]

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.swift' | xargs swiftlint lint --quiet --force-exclude
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.swift' | xargs swiftformat --lint
```

`--force-exclude` honours the `excluded:` list in `.swiftlint.yml` for explicitly passed paths (`SampleData.swift`). Verify zero warnings and zero errors in the changed files and fix any before proceeding. SwiftFormat must report `0/N files require formatting`: the PostToolUse hook formats every Swift file written with Edit or Write, so a flagged file was edited another way (Bash, Xcode) or the hook stopped running. Run `swiftformat` on the flagged files and commit them as `chore: apply SwiftFormat`. If no Swift files changed, skip. Do not expand the PR with unrelated lint fixes.

## 3. Build

[kit: replace with {{BUILD_CMD}}]

```
xcodebuild -project Pulse.xcodeproj -scheme Pulse -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build 2>&1 | tail -20
```

If the build fails, stop and report the errors.

## 4. Test

[kit: replace with {{TEST_CMD}}]

Run `swift test` and verify all tests pass. If any fail, stop and report.

## 5. Localization

[kit: iOS String Catalog only (scripts/translate.py); delete for other stacks]

Run `python3 scripts/translate.py stats`. If any strings are missing translations:

1. Invoke `/translate` to generate them
2. Commit as `chore: add missing translations`
3. Include the 5 sample translations from `/translate` in the PR body under "Translations to review"

If coverage is already 100%, continue.

## 6. Audits

Each audit is a fresh subagent context (~10k-token system prompt + file reads). Gate and cap before launching.

### 6a. Triage diff size

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --shortstat
git diff {{DEFAULT_BRANCH}}...HEAD --name-only | wc -l
```

If **changed lines < 100 AND files < 5**, skip audits. Note in the PR body: "Audits skipped (small diff: X files, Y lines)." Continue to step 7.

### 6b. Pick at most 3 auditors

[kit: iOS/Axiom auditor table; for other stacks replace with equivalent review agents or a single /code-review run]

Walk the table top to bottom against the changed file types and take the first 3 matches:

| Auditor | Runs when the diff touches |
|---|---|
| `axiom:concurrency-auditor` | `*ViewModel.swift`, actors, async logic |
| `axiom:security-privacy-scanner` | `*Service.swift`, networking, `*Manager.swift`, data persistence |
| `axiom:swiftui-performance-analyzer` | `*View.swift` |
| `axiom:memory-auditor` | `*ViewModel.swift`, observers, async logic |
| `axiom:swiftui-architecture-auditor` | `*View.swift` |
| `axiom:swift-performance-analyzer` | `*Manager.swift`, data persistence |

### 6c. Launch as background subagents

Launch the selected auditors with `run_in_background: true` and `model: "haiku"`. Auditors are read-only grep/read tasks and every finding is verified in step 7 before action; Haiku is a fraction of Sonnet's price with no quality impact behind that gate. If one auditor's findings prove consistently noisy across PRs, bump that one to `sonnet`.

[kit: Axiom-only; delete for non-iOS] **`--sim`**: if the arguments contain `--sim`, also launch `axiom:simulator-tester` in the background against the changed screens, and tell the user up front that it can take up to an hour. Without `--sim`, the PR body's Verification section says "Simulator: not run" and names the UI that is therefore unverified.

They report back automatically when done; do NOT poll, sleep, or check on them. While they run, draft the PR title and body (step 9) so the wait is productive.

## 7. Fix Audit Findings

Wait for all background auditors to report back. Fix valid findings whose lines are inside this PR's diff. Pre-existing issues in files the PR touched are not this PR's scope: invoke `/add-todo` for each (default P2) so nothing is silently dropped. A finding is a false positive if `.claude/rules/` says so; note why it was skipped.

Commit fixes as `chore: fix audit findings`, then re-run lint, build and test.

## 8. Docs in the PR

[kit: adapt the doc paths and triggers below to this project]

Update the docs that describe what this PR changed, in this branch, never counts:

| Change | Update |
|---|---|
| User-visible feature added | `docs/PRODUCT_OVERVIEW.md` feature list and `README.md` Features section |
| `Pulse/App/**` changed, or a manager/service added | `agent_docs/modules/ios-architecture.md` (key files, structure) |
| Build/test commands or tech stack changed | `README.md` |
| A lesson worth keeping | the matching `.claude/rules/*.md` |

Commit as `docs: ...`. Test and PR counts are written only in the `latestPR` line of `memory/MEMORY.md` (by `/post-merge`).

## 9. Push & Create PR

- Push: `git push -u origin HEAD`
- `gh pr create --base {{DEFAULT_BRANCH}}` with a conventional-commit-style title and this body:
  - **Summary**: 1-3 bullets
  - **Verification**: build, `swift test`, lint, localization coverage, simulator (ran with findings, or "not run") and what stays unverified
  - **Audit Results**: auditors run and outcome, or "skipped (small diff)"
  - **Translations to review**: only when step 5 added any
  - **Test Plan**: manual checks for the reviewer only; automated checks belong in Verification

## 10. Changelog

Add one line under `## [Unreleased]` in `CHANGELOG.md`, in the right Keep-a-Changelog category (Added, Changed, Fixed, Removed), at most 140 characters, ending with `(PR #N)`. Commit `docs: changelog for #N` and push.

## 11. Report

Print the PR URL and a one-line summary.
