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

Write what applies from the skill into the plan: the implementer sees the plan and the code, not this session.

## 3. Read Existing Code

- Read every file you plan to modify
- Read additional files only if you genuinely need their patterns to make a decision; don't pre-load "related" files speculatively
- Rules in `.claude/rules/*.md` auto-load as project instructions; do NOT re-read them
- Consult the architecture doc only when the task touches architecture-level concerns (managers, DI container, navigation graph, routing)

## 4. Plan (Mandatory)

- **Enter plan mode via `EnterPlanMode`. No exceptions.** Write the plan to the path plan mode gives you.
- **Open with at most five lines**: what changes, and which decisions the user must make. The sections below follow.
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

## 5. Start at Once

After approval, start immediately: no model check, no question. Backend work comes first, in this session (step 6); then step 7 hands the client code to the `implementer` subagent.

## 6. Backend First (when applicable)

In the backend repo:

1. Branch off its integration branch with the same type prefix
2. Create migrations with its migration skill (`/new-migration` in pulse-backend), which applies them to the live database and verifies with `supabase migration list`
3. Update its API contracts in the same PR
4. `gh pr create --base <its integration branch>`

Do not wait for the merge. Continue with this repo immediately; the client PR body opens with `**Prerequisite:** <backend repo> #N`, the line `/merge-it` reads to merge both in order.

## 7. Branch and Implement

- Branch off the integration branch with the type prefix (`feature/`, `fix/`, `chore/`, `refactor/`)
- Launch the `implementer` agent with the plan file path, the branch, the integration branch and the scope: the repo and the part of the plan it implements (one launch per repo). Wait for its report; it commits in logical units, builds and tests
- Answer its open questions with `SendMessage` to the same agent; stop and ask the user only when the decision is theirs

## 8. Review

Review `git diff <integration branch>...HEAD` against the plan and `.claude/rules`, and weigh the report's deviations. Make small fixes directly and commit them; send larger ones back to the same implementer with `SendMessage`, then review its new commits. Name the deviations you keep in the PR summary.

When the task is a tracker package, tick its items in the tracker on this branch and commit `docs: tick off <package>`; `/post-merge` reads the tracker to name the next package.

## 9. Ship

Invoke `/open-pr`. Do NOT run its steps by hand; the skill is the checklist.

## 10. Report

Tell the user the PR is ready with the URL.
