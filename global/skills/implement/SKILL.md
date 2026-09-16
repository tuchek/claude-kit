---
name: implement
description: Use when starting any non-trivial implementation task (feature, fix, refactor) that needs the full quality workflow
user_invocable: true
---

# Implement Workflow

Run these steps in order for every implementation task. Do NOT skip steps, even for "simple" changes.

## Plan Mode Is Mandatory

`/implement` always enters plan mode in step 4 and waits for user approval before any code is written. There is no escape hatch: no "this looks small", no "obvious fix", no "the user already described it clearly". If a task is genuinely a one-line typo or modifier swap, the user should describe the change directly, not invoke `/implement`. Invoking `/implement` is itself a signal that the work is non-trivial and requires a plan.

Skipping plan mode produced rework, missed edge cases, and quality regressions. The plan is the quality gate, not a formality.

## Project Contract

This skill is user-level and runs in any project. Read these from the project `CLAUDE.md` before acting:

- **Integration branch**: the branch in "PRs target `<branch>`". If absent: `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).
- **Pre-plan skills**: the "Skills to invoke before planning" list (Axiom routers for iOS, web skills for Next.js).
- **Backend repo**: the sibling repo named under "Backend", if any.
- **Architecture doc**: the module doc named under "Architecture", if any.

If a statement this skill needs is missing, stop and tell the user which line to add to `CLAUDE.md`.

## 1. Understand the Task

- Read the task description (plan file, user message, TODO item, feature spec)
- Identify which files will likely be touched and which layers (views, state, services, models, tests)
- **Backend scope**: if the project names a backend repo, decide whether this task needs new or modified tables, RLS policies, edge functions, or realtime subscriptions. If yes, the backend work is part of this implementation, not a follow-up

## 2. Invoke the Pre-Plan Skill

Invoke the **single most relevant** skill from the project's pre-plan list BEFORE writing the plan or any code. Invoke a second only if the first explicitly cross-links to it. Loading several up-front is the biggest token waste in this workflow.

Note what you learned from the skill and apply it during implementation.

## 3. Read Existing Code

- Read every file you plan to modify
- Read additional files only if you genuinely need their patterns to make a decision; don't pre-load "related" files speculatively
- Rules in `.claude/rules/*.md` auto-load as project instructions; do NOT re-read them
- Consult the architecture doc only when the task touches architecture-level concerns (managers, DI container, navigation graph, routing)

## 4. Plan (Mandatory)

- **Enter plan mode via `EnterPlanMode`. No exceptions.** Write the plan to the path plan mode gives you.
- The plan must cover, at minimum:
  - **Files to create / modify**: explicit list with brief intent per file
  - **Data flow**: how the change moves through the layers (models, services, managers, views, or the relevant subset)
  - **Risks and edge cases**: empty/loading/error states, scope, accessibility, localization, concurrency
  - **Test strategy**: what new tests are added, what existing tests need updating
- **If backend work was identified in step 1**, the plan must include a "Backend" section covering:
  - Migrations: table schema, columns, constraints, indexes
  - RLS policies: who can read/write what
  - Edge functions, if the feature needs server-side logic
  - The live service implementation in this repo replacing the mock
- Backend and client steps should be interleaved logically (schema, then model, then service, then views), not "all backend then all client"
- **Wait for explicit user approval before exiting plan mode.** Do not start coding until the user accepts the plan or requests revisions you then incorporate.

## 5. Model Check

After approval, apply the model rule in the global `CLAUDE.md` Defaults.

## 6. Backend First (when applicable)

In the backend repo:

1. Branch off its integration branch with the same type prefix
2. Create migrations with its migration skill (`/new-migration` in pulse-backend), which applies them to the live database and verifies with `supabase migration list`
3. Update its API contracts in the same PR
4. `gh pr create --base <its integration branch>`

Do not wait for the merge. Continue with this repo immediately; the client PR body names the backend PR as a prerequisite.

## 7. Branch and Implement

- Branch off the integration branch with the type prefix (`feature/`, `fix/`, `chore/`, `refactor/`)
- Implement in small logical commits (one per logical unit)
- Follow the patterns from the pre-plan skill, `.claude/rules`, and existing code

## 8. Ship

Invoke `/open-pr`. Do NOT run its steps by hand; the skill is the checklist.

## 9. Report

Tell the user the PR is ready with the URL.
