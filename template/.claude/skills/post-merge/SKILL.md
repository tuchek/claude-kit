---
name: post-merge
description: Post-merge cleanup — sync branches, update docs, ask what's next
user_invocable: true
---

# Post-Merge Workflow

Run these steps after a PR has been merged to `{{DEFAULT_BRANCH}}`.

## File Reference

All paths relative to repo root:

| File | Path |
|------|------|
| Changelog | `CHANGELOG.md` |
| Memory index | `memory/MEMORY.md` |
| TODO | `{{TODO_PATH}}` |
| README | `README.md` |
| Product overview | `docs/PRODUCT_OVERVIEW.md` [kit: delete row if not present] |
| Architecture module doc | `agent_docs/modules/` [kit: fill with this project's architecture doc, or delete row] |
| Plan files (repo) | `agent_docs/plans/<feature-name>.md` |

## 1. Sync Local State

```bash
git fetch --prune
git checkout {{DEFAULT_BRANCH}}
git pull
```

## 2. Clean Up Plan File

Plan-mode plan files live outside the repo (`~/.claude/plans/`) and need no cleanup. Check `agent_docs/plans/` for a plan file matching the merged branch/feature and delete it. Leave unrelated plan files alone.

## 2.5. Triage Docs

Each doc in step 3 is a Read + Edit. To avoid paying that cost when nothing changed, build a doc-update plan first.

Run:
```bash
git log --oneline -5
git diff HEAD~1 HEAD --name-only
```

Then decide which docs actually need updating:

[kit: at setup, rewrite the trigger paths below with this project's real source/test layout]

| Doc | Update when |
|-----|-------------|
| `CHANGELOG.md` | Always (this is the canonical record) |
| `memory/MEMORY.md` | Test files changed (test count) OR PR is non-trivial (`latestPR` line) |
| `{{TODO_PATH}}` | TODO was touched in the merge OR the PR closed open items |
| `README.md` | User-visible features added OR test count changed |
| `docs/PRODUCT_OVERVIEW.md` | Feature source code added/changed OR live service files changed |
| Architecture module doc | App entry changed OR new managers/services added |

Skip any doc whose trigger didn't fire — note the skip in the final report so the user can override.

## 3. Update Documentation

Update only the docs flagged in step 2.5. The mapping below is the schema for each — use it when the trigger fired.

### CHANGELOG.md
- Add an entry under `## [Unreleased]` in the appropriate category:
  - **Added** — new features or capabilities
  - **Changed** — changes to existing functionality
  - **Deprecated** — features that will be removed
  - **Removed** — features that were removed
  - **Fixed** — bug fixes
  - **Security** — vulnerability fixes
- Each entry: one line, human-readable, with PR number — e.g. `- Mood Match intent-driven place discovery (PR #107)`
- Keep entries concise — this is for release notes, not implementation details

### memory/MEMORY.md
- Update "Latest PR" in Quick Reference
- Update test count if tests were added
- Move completed items from "What's Next" if applicable

### TODO
- Remove completed items (do NOT leave `[x]` checkboxes — completed work lives in git history and CHANGELOG.md)
- Remove entire subsections that have no remaining open items — don't keep empty headers or "all completed" notes
- Add any new items discovered during the work

### docs/PRODUCT_OVERVIEW.md
- Update PR count and test count in "Current State" paragraph
- Add new features to the feature descriptions
- Update data model section if tables were added

### README.md
- Update test count if listed
- Update feature descriptions if features were added

### Architecture module doc
- Update test count
- Update file structure listing if files were added
- Update key files table if managers/services changed

## 4. Commit Doc Updates

Run `git status --short` first. If the working tree is clean, skip this step entirely — no commit, no push.

Otherwise stage and commit only what actually changed:
```
git add -u CHANGELOG.md memory/ docs/ README.md agent_docs/
git commit -m "chore: update docs after <branch-name> merge"
git push
```

`git add -u` only stages tracked files that have modifications, so unchanged docs are quietly omitted.

## 5. Report & Ask

Print a summary:
- What was merged
- What docs were updated
- Current state of `{{DEFAULT_BRANCH}}`

Then ask: **"What would you like to work on next?"**
