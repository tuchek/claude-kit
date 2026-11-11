---
name: implement
description: Use when starting any non-trivial implementation task (feature, fix, refactor) that needs the full quality workflow
user_invocable: true
---

# Implement Workflow

Plan in plan mode, hand the approved plan to implementers, review their work against the plan, ship through `/open-pr`. Run the steps in order; none is optional because a change looks simple.

## Plan Mode Comes First

Enter plan mode with `EnterPlanMode` before step 1 and stay in it through step 4; if the session is already in plan mode, carry on. The model that writes the plan is the one that should read the task and the code, and under `opusplan` only plan mode runs on Opus.

Every run plans and waits for the user's approval before any code is written. A one-line fix is something the user describes directly; invoking `/implement` is their signal that the work needs a plan. Skipped plans produced rework, missed edge cases and quality regressions: the plan is the quality gate.

**Continuing an approved plan.** A plan from this workflow ends with an `After approval` line that points back here (step 4). When you arrive that way, because the user approved the plan with a cleared context, the session was compacted, or they ask you to continue a plan by name, do not plan again: go to step 5 with that plan. Any other invocation is a new task and gets a new plan.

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

## 4. Plan

- Write the plan yourself, to the path plan mode gives you. A `Plan` agent would repeat your reading on the same model.
- **Open with at most five lines**: what changes, which decisions the user must make, and the implementer line: `Implementer: <Sonnet|Opus>, <medium|high|xhigh|max> because <reason>`. The model and the effort are your call as the planner: decide them for this plan and give the reason every time, so the user can overrule the line at approval. With a parallel split, each part carries its own line. The sections below follow.
- **Implementer effort** follows what the plan leaves open. Thinking already scales with the difficulty of each step, so a lower level mostly saves steps and wall-clock time on work the plan has pinned down, and the build, the tests and your review catch what it misses:
  - `medium`: the plan states the exact edits (copy, config, asset or token swaps, one change repeated across files).
  - `high`: the work repeats a pattern the code already has, and the plan names it (another page, component, endpoint or test like an existing one).
  - `xhigh`: the implementer designs within the plan (new components or logic, layout, animation, anything judged by eye).
  - `max`: the plan is settled but the code is easy to get subtly wrong (actor isolation and concurrency, state that crosses layers, a change to persisted or decoded data).
  - Between two levels, take the higher. Work the review had to send back at one level goes one level up the next time.
- **Implementer model** is Sonnet, or Opus when the plan hands the implementer a judgment it could not settle (options to pick between at the code, pass or fail calls on live behavior, a sibling-repo scope with its own rules). Effort is the cheaper lever: try `Sonnet, max` before Opus when the plan is settled.
- The plan must cover, at minimum:
  - **Files to create / modify**: explicit list with brief intent per file
  - **Data flow**: how the change moves through the layers (models, services, managers, views, or the relevant subset)
  - **Risks and edge cases**: empty/loading/error states, scope, accessibility, localization, concurrency
  - **Test strategy**: what new tests are added, what existing tests need updating
- **Parallel split**, when the Swift work covers 10 or more files in two or more layers or surfaces with a clean contract between them. One implementer otherwise: a part costs about 6 to 7 minutes of fixed work (orient, a cold build of about 3 minutes in its fresh worktree, test, report; the parts pay the cold build at the same time), the skeleton about 3 and the merge about 2, so a smaller job gains nothing. The section holds:
  - **Contract**: the code every part compiles against, written out: model fields, protocol methods, the ViewModel's published surface, the mock service
  - **Parts**: a name, a model and effort, the files it owns and the tests it writes. Every file belongs to exactly one part. A file two parts would touch (Package.swift, AppContainer, AppEnvironmentModifier, SampleData, the mock service) belongs to the skeleton, or to the main session after the merge
  - Split by layer (data: models, services and their tests; UI: ViewModels, views and their tests) or by surface (one part per screen or flow a multi-surface feature touches)
- **If backend work was identified in step 1**, the plan must include a "Backend" section covering:
  - Migrations: table schema, columns, constraints, indexes
  - RLS policies: who can read/write what
  - Edge functions, if the feature needs server-side logic
  - The live service implementation in this repo replacing the mock
- Backend and client steps should be interleaved logically (schema, then model, then service, then views), not "all backend then all client"
- **End with the hand-off**, one line: `After approval (main session): /implement step 5 with this plan, <plan path>`. If the user approves with a cleared context or the session is compacted, the plan is what survives, and this line brings the next context back into the workflow.
- **Complex plan** (an implementer line that names Opus or `max`, a parallel split, or backend schema, RLS or persisted-data changes): launch the `second-opinion` agent with the plan path, and fold in what holds up before asking for approval.
- **Ask for approval and wait.** Nothing is written until the user accepts the plan; revisions they ask for go into the plan first.

## 5. Start at Once

After approval, start immediately: no model check, no question. The implementers launch first; the backend work (step 6) happens while they run.

1. Branch off the integration branch with the type prefix (`feature/`, `fix/`, `chore/`, `refactor/`).
2. **Without a split**: launch the `implementer` agent with the plan file path, the branch, the integration branch and the scope: the repo and the part of the plan it implements (one launch per repo). Pass the line's effort as the Agent tool's `effort` on every launch, and `model: "opus"` when the line says Opus.
3. **With a split**: write the skeleton yourself from the plan's Contract: every planned new file as a stub carrying the contract's signatures (bodies that compile, `fatalError("skeleton")` where a value is needed), the mock service complete, Package.swift `sources:` updated, `swift build` green, one commit `feat: skeleton for <feature>`. Then give each part a tree and a branch at the skeleton:

   ```bash
   git worktree add .claude/worktrees/wt-a -b <feature-branch>-a <feature-branch>
   ```

   `.claude/worktrees/` is excluded through `.git/info/exclude`. A `wt-a` left by an abandoned run blocks the command: `git worktree remove` it first, and ask the user when it refuses (uncommitted work). The trees and part branches live until the PR merges, and `/post-merge` removes them with their DerivedData. Launch every part in one message so they run concurrently, each with the plan path, its worktree path as the repo, its branch, the feature branch as its base and its file list, with its own effort and model passed as in 2.

Answer an implementer's open questions with `SendMessage` to the same agent; stop and ask the user only when the decision is theirs.

## 6. Backend (when applicable), While the Implementers Run

In the backend repo:

1. Branch off its integration branch with the same type prefix
2. Create migrations with its migration skill (`/new-migration` in pulse-backend), which applies them to the live database and verifies with `supabase migration list`
3. Update its API contracts in the same PR
4. `gh pr create --base <its integration branch>`

Do not wait for the merge. The client PR body opens with `**Prerequisite:** <backend repo> #N`, the line `/merge-it` reads to merge both in order. If writing the SQL changes the contract the plan gave the implementers (an RPC's name, arguments or columns), send the change to the implementer that owns the live service with `SendMessage`.

## 7. Merge and Verify (split only)

When every part has reported, in the main checkout on the feature branch:

```bash
git merge --no-edit <feature-branch>-a && git merge --no-edit <feature-branch>-b
```

Disjoint file lists merge clean; a conflict means the plan's split was wrong, resolve it by hand. Run the build and `swift test` on the merged tree: each part verified itself against the skeleton, and this is the first build of their work together. Fix a small integration gap directly and commit it; send a larger one to the part that owns the file with `SendMessage`, merge its new commits and build again. Leave the trees and part branches in place: a fix in steps 8 and 9 can still go back to the part that owns the file, and `/post-merge` removes them after the merge.

## 8. Review

Review `git diff <integration branch>...HEAD` against the plan and `.claude/rules`, and weigh every report's deviations. Make small fixes directly and commit them; send larger ones back to the implementer that owns the file with `SendMessage`, then review its new commits. Name the deviations you keep in the PR summary.

When this review runs on Sonnet (`opusplan` outside plan mode), consult the advisor on the diff against the plan before `/open-pr`. On Opus or Fable the review is already the stronger model's, so skip the consult.

When the task is a tracker package, tick its items in the tracker on this branch and commit `docs: tick off <package>`; `/post-merge` reads the tracker to name the next package.

## 9. Ship

Invoke `/open-pr`. Do NOT run its steps by hand; the skill is the checklist.

## 10. Report

Tell the user the PR is ready with the URL.
