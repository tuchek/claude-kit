---
name: open-pr
description: Use when a branch is ready to ship and needs the full pre-PR quality pipeline before review
user_invocable: true
---

# Open PR Workflow

Run these steps in order. Stop and report if any step fails.

## 1. Pre-Flight

- Run `git branch --show-current`. If the current branch is `{{DEFAULT_BRANCH}}` or `main`, stop — never open a PR from an integration branch. Report and ask the user to branch first.
- Run `git status` to check for uncommitted changes. If there are any, ask the user whether to commit or stash them.
- Run `git log {{DEFAULT_BRANCH}}..HEAD --oneline` to see all commits that will be in this PR.
- If there are no commits ahead of `{{DEFAULT_BRANCH}}`, stop — nothing to PR.
- **Backend check** [kit: delete unless there is a companion backend repo]: If the PR includes live service/API changes, verify the corresponding backend migration exists in `{{BACKEND_REPO}}`.

## 2. Lint (changed files only)

List the source files changed in this PR:

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d
```

Run the lint command from CLAUDE.md against those files. Verify **zero warnings and zero errors in the changed files** and fix any before proceeding. If no source files changed, skip this step. (Project-wide lint debt is kept at zero by the PostToolUse format/lint hook — do not expand the PR with unrelated lint fixes.)

## 3. Build

Run the build command from CLAUDE.md. If the build fails, stop and report the errors.

## 4. Test

Run the test command from CLAUDE.md and verify all tests pass. If any fail, stop and report.

## 4.5. Localization Gate

[kit: localized apps only — requires `/translate` and `scripts/translate.py`; delete this step otherwise]

Run `python3 scripts/translate.py stats`. If any strings are missing translations:

1. Invoke `/translate` to generate them
2. Commit as `chore: add missing translations`
3. Include the 5 sample translations from `/translate` in the PR body under a "Translations to review" heading

If coverage is already 100%, continue.

## 5. Audit (per Audit Matrix)

Each audit is a fresh subagent context (~10k-token system prompt + file reads). To control cost, gate and cap before launching.

### 5a. Triage diff size

Run:
```bash
git diff {{DEFAULT_BRANCH}}...HEAD --shortstat
git diff {{DEFAULT_BRANCH}}...HEAD --name-only | wc -l
```

If **changed lines < 100 AND files < 5** → skip audits entirely. Note in the PR body: "Audits skipped (small diff: X files, Y lines)." Continue to step 6.

Otherwise proceed to 5b.

### 5b. Pick at most 3 auditors

[kit: the matrix below is the iOS (Axiom) version — for other stacks, replace the auditor list with the stack's equivalents, or replace steps 5b–5c with a single `/code-review` run]

Walk this priority list against the changed file types and take the first 3 matches:

1. `axiom:concurrency-auditor` — async logic, ViewModels, actors
2. `axiom:security-privacy-scanner` — services, networking, managers, data persistence
3. `axiom:swiftui-performance-analyzer` — View files
4. `axiom:memory-auditor` — ViewModels, async logic, observers
5. `axiom:swiftui-architecture-auditor` — View files
6. `axiom:swift-performance-analyzer` — managers, data persistence

| Changed files match | Eligible auditors (in priority order) |
|---|---|
| `**/*View.swift` | swiftui-performance-analyzer, swiftui-architecture-auditor |
| `**/*ViewModel.swift` or async logic | concurrency-auditor, memory-auditor |
| `**/*Service.swift` or networking | security-privacy-scanner |
| `**/*Manager.swift` or data persistence | security-privacy-scanner, swift-performance-analyzer |
| Multiple files across modules | union of the above, capped at 3 |

### 5c. Launch as background subagents

Launch the selected auditors with `run_in_background: true` and `model: "haiku"`. Auditors are read-only grep/read tasks, and every finding is verified in step 6 before action — Haiku is 10x cheaper than the main-session model with no quality impact behind that gate. If a specific auditor's findings prove consistently noisy across PRs, bump that one auditor to `sonnet`.

They report back automatically when done — do NOT poll, sleep, or check on them. While they run, draft the PR title and body (step 7's content) so the wait is productive.

## 6. Fix Audit Findings

Wait for all background auditors to report back (finish drafting the PR body in the meantime). Fix **all valid findings** — including pre-existing issues in the changed files, not just issues introduced by this PR. We keep the codebase clean as we go. Commit fixes as `chore: fix audit findings`.

After fixing, re-run lint + build + test to verify nothing broke. If a finding is a false positive (check `.claude/rules/` for known false positives), skip it.

**Skipped findings**: For any valid finding that is intentionally skipped (out of scope, pre-existing in untouched files, or deferred), invoke `/add-todo` to track it. This ensures nothing is silently dropped.

## 7. Push & Create PR

- Push: `git push -u origin HEAD`
- Create PR to `{{DEFAULT_BRANCH}}` with a conventional-commit-style title and a body containing:
  - Summary (1-3 bullet points)
  - Audit Results (clean or list issues)
  - Test Plan (checklist)

## 8. Report

Print the PR URL and a one-line summary.
