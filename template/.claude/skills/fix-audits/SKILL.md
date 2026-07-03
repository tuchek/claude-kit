---
name: fix-audits
description: Use when audit or health-check findings exist and the user wants them resolved (e.g. "fix all audit findings")
user_invocable: true
---

# Fix Audit Findings

Verify and fix findings from auditor agents (auditors, health-check, code review). Mirrors `/open-pr` step 6 but runs standalone.

## 1. Collect

- Use the audit findings already in this conversation (most recent audit/health-check/review output)
- If none are in context, ask the user where the findings are (report file path or paste)

## 2. Verify Each Finding

**Never fix blind — automated audits produce false positives.**

For each finding:
- Check `.claude/rules/*.md` known false positives first
- Read the flagged code and confirm the issue is real in context
- Classify: **valid-fix-now** / **false positive** (skip, one-line justification) / **valid-but-deferred** (out of scope or untouched files)

## 3. Fix

- Fix all valid-fix-now findings
- Group into logical commits: `chore: fix audit findings` (split by area if many)
- For each valid-but-deferred finding, invoke `/add-todo` so nothing is silently dropped

## 4. Verify Nothing Broke

- Lint changed files with the lint command from CLAUDE.md (zero warnings)
- Run the build command from CLAUDE.md
- Run the test command from CLAUDE.md — all pass

## 5. Report

Summary table: fixed / false positives / deferred-to-TODO, with one line each.
