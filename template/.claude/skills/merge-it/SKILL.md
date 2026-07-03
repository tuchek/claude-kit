---
name: merge-it
description: Merge current PR and run post-merge cleanup
user_invocable: true
---

# Merge & Post-Merge

## 1. Find the PR

Run `gh pr view --json number,title,state` to get the current branch's PR. If no PR exists, stop and report.

## 2. Merge

```bash
gh pr merge --squash --delete-branch
```

If the merge fails, stop and report the error.

## 3. Post-Merge

Invoke the `/post-merge` skill to run the full post-merge workflow (sync branches, clean up plans, update docs, report).
