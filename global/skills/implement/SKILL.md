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

**Continuing an approved plan.** When the user asks you to continue a plan they already approved (the context was cleared or compacted, or it is a new session), do not plan again: read the plan, check how far the work has come (the branch, its commits, any implementer still running) and pick up at the step that follows. Any other invocation is a new task and gets a new plan.

## Project Contract

This skill is user-level and runs in any project. Read these from the project `CLAUDE.md` before acting:

- **Integration branch**: the branch in "PRs target `<branch>`". If absent: `development` when that branch exists, otherwise the remote default (`git symbolic-ref refs/remotes/origin/HEAD`).
- **Pre-plan skills**: the "Skills to invoke before planning" list (Axiom routers for iOS, web skills for Next.js, the Android skills plugin).
- **Backend repo**: the sibling repo named under "Backend", if any.
- **Architecture doc**: the module doc named under "Architecture", if any.

If a statement this skill needs is missing, stop and tell the user which line to add to `CLAUDE.md`.

## 1. Understand the Task

- Read the task description (plan file, user message, TODO item, feature spec)
- Identify which files will likely be touched and which layers (views, state, services, models, tests)
- **Backend scope**: if the project names a backend repo, decide whether this task needs new or modified tables, RLS policies, edge functions, or realtime subscriptions. If yes, the backend work is part of this implementation, not a follow-up

## 2. Invoke the Pre-Plan Skill

Invoke the single most relevant skill from the project's pre-plan list before writing the plan. Invoke a second only if the first explicitly cross-links to it: a loaded skill stays in context and is re-read on every later request.

Write what applies from the skill into the plan: the implementer sees the plan and the code, not this session.

## 3. Read Existing Code

- Read every file you plan to modify
- Read additional files only if you need their patterns to make a decision; don't pre-load "related" files speculatively
- To find where something lives or how widely a pattern is used, send `Explore` and read only what it points at: whatever you read yourself stays in this context for the rest of the session
- The plan names only APIs you have checked: in the code, or through `docs` for a library or platform API not yet verified in this session
- Rules in `.claude/rules/*.md` auto-load as project instructions; do not re-read them
- Consult the architecture doc only when the task touches architecture-level concerns (managers, DI container, navigation graph, routing)

## 4. Plan

- Write the plan yourself, to the path plan mode gives you. A `Plan` agent would repeat your reading on the same model.
- **Open with at most five lines**: what changes, which decisions the user must make, and the implementer line: `Implementer: <Sonnet|Opus>, <medium|high|xhigh|max> because <reason>`. The model and the effort are your call as the planner: decide them for this plan and give the reason every time, so the user can overrule the line at approval. When the plan has parts, each part carries its own line. The sections below follow.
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
  - **Test strategy**: what new tests are added, what existing tests need updating, and for work judged by eye, which rendered checks the implementer runs and which stay with you
- **Parts**, when the job is more than one implementer should carry. One implementer is the default: every part starts cold (it reads the plan and the code again, builds in a fresh tree, tests and reports), so a small job gains nothing. The section holds the shape (parallel parts, stages, or both), the contract and the parts:
  - **Parallel parts**, for work that separates cleanly by layer (data: models, services and their tests; UI: ViewModels, views and their tests) or by surface (one part per screen, page section or flow). In the Swift repos a part costs about 6 to 7 minutes of fixed work (orient, a cold build of about 3 minutes in its fresh worktree, test, report; the parts pay the cold build at the same time), the skeleton about 3 and the merge about 2, so split from about 10 files in two or more layers or surfaces. Elsewhere, split when each part is clearly worth more than its cold start
  - **Stages**, for work where one piece builds on another (a foundation, then the pages that use it) or that is too large for one run. They run one after another on the feature branch, each a fresh implementer, so no agent carries the whole job in its context
  - **Contract**: what every part builds against, written out: model fields, protocol methods, the ViewModel's published surface, the mock service; on the web, the shared tokens, class names, element ids and function names
  - **Per part**: a name, its implementer line, the files it owns and the tests it writes. Every file belongs to exactly one part. A file two parts would touch (Package.swift, AppContainer, AppEnvironmentModifier, SampleData, the mock service; elsewhere `package.json` with its lockfile, the route or navigation registry, Gradle's version catalog, `AndroidManifest.xml`) belongs to the skeleton, or to you after the merge. Where a repo keeps everything in a few files (a one-page site's `index.html`, `style.css` and `main.js`), a part owns named regions of them instead, and the lines that wire the parts together (init calls, imports, nav entries) are yours after the merge
- **If backend work was identified in step 1**, the plan must include a "Backend" section covering:
  - Migrations: table schema, columns, constraints, indexes
  - RLS policies: who can read/write what
  - Edge functions, if the feature needs server-side logic
  - The live service implementation in this repo replacing the mock
- Backend and client steps should be interleaved logically (schema, then model, then service, then views), not "all backend then all client"
- **Complex plan** (an implementer line that names Opus or `max`, parallel parts, or backend schema, RLS or persisted-data changes): launch the `second-opinion` agent with the plan path, and fold in what holds up before asking for approval. Skip it when you are planning on Fable: it would be the same model reading its own plan.
- **Ask for approval and wait.** Nothing is written until the user accepts the plan; revisions they ask for go into the plan first.

## 5. Start at Once

After approval, start immediately: no model check, no question. The implementers launch first; the backend work (step 6) happens while they run.

1. Branch off the integration branch with the type prefix (`feature/`, `fix/`, `chore/`, `refactor/`).
2. **Without parallel parts**: launch the `implementer` agent with the plan file path, the branch, the integration branch and the scope: the repo and the part of the plan it implements (one launch per repo). Pass the line's effort as the Agent tool's `effort` on every launch, and `model: "opus"` when the line says Opus. Stages launch one at a time, each a new `implementer` with its own line, once the stage before it has reported and you have looked over its commits.
3. **With parallel parts**: when the parts build against each other's code, first write the skeleton yourself from the plan's Contract. In Swift that is every planned new file as a stub carrying the contract's signatures (bodies that compile, `fatalError("skeleton")` where a value is needed), the mock service complete, Package.swift `sources:` updated and `swift build` green, in one commit `feat: skeleton for <feature>`. In Kotlin or TypeScript the same: stubs that compile (`TODO("skeleton")`, `throw new Error("skeleton")`) and a green `assembleDebug` or `tsc --noEmit`. Parts that share only names, like the sections of one page, need no skeleton. Then give each part a tree and a branch off the feature branch:

   ```bash
   git worktree add .claude/worktrees/wt-<part> -b <feature-branch>-<part> <feature-branch>
   ```

   `.claude/worktrees/` is excluded through `.git/info/exclude`. A tree left by an abandoned run blocks the command: `git worktree remove` it first, and ask the user when it refuses (uncommitted work). Make the trees this way rather than with the Agent tool's `isolation: "worktree"`: that tree starts from the remote default branch, not from your feature branch and its skeleton, and `/post-merge` removes trees by these names and leaves the Agent tool's own alone. The trees and part branches live until the PR merges, and `/post-merge` removes them with their DerivedData. A new tree holds only tracked files: before launching, install what the build needs in it (`npm ci`) and copy the ignored local config it reads (`.env.local`, Android's `local.properties` unless `ANDROID_HOME` is set). Launch every part in one message so they run concurrently, each with the plan path, its worktree path as the repo, its branch, the feature branch as its base and its files or regions, with its own effort and model passed as in 2.

Answer an implementer's open questions with `SendMessage` to the same agent; stop and ask the user only when the decision is theirs.

## 6. Backend (when applicable), While the Implementers Run

In the backend repo:

1. Branch off its integration branch with the same type prefix
2. Create migrations with its migration skill (`/new-migration`, which the kit's backend sheet installs), which applies them to the live database and verifies with `supabase migration list`
3. Update its API contracts in the same PR
4. `gh pr create --base <its integration branch>`

Do not wait for the merge. The client PR body opens with `**Prerequisite:** <backend repo> #N`, the line `/merge-it` reads to merge both in order. If writing the SQL changes the contract the plan gave the implementers (an RPC's name, arguments or columns), send the change to the implementer that owns the live service with `SendMessage`.

## 7. Merge and Verify (parallel parts only)

When every part has reported, in the main checkout on the feature branch:

```bash
git merge --no-edit <feature-branch>-<part> && git merge --no-edit <feature-branch>-<other part>
```

Disjoint file lists merge clean, and a conflict there means the plan's split was wrong. Parts that own regions of one file can conflict where the regions meet. Resolve either by hand, then add the wiring the plan left to you. Run the project's build and tests on the merged tree: each part verified itself alone, and this is the first build of their work together. Fix a small integration gap directly and commit it; a larger one goes where step 8 sends a fix, and you merge the new commits and build again. Leave the trees and part branches in place: a fix in steps 8 and 9 can still go back to the part that owns the file, and `/post-merge` removes them after the merge.

## 8. Review

Review `git diff <integration branch>...HEAD` against the plan and `.claude/rules`, and weigh every report's deviations. Name the deviations you keep in the PR summary.

Where a fix goes:

- **Small**: make it yourself and commit it.
- **Larger, in what an implementer just built**: back to that implementer with `SendMessage`, then review its new commits. Check its size first: the notification that it stopped reports `subagent_tokens`, and past about 300k a fresh `implementer` is cheaper, briefed with the plan path, the branch, the findings and the files, at the same model and effort.
- **Work that needs its own plan**, even on the same code: a fresh implementer.

A resumed agent re-reads everything it has seen on every step, and re-caches all of it once it has sat idle for a few minutes, so a second round on a large agent is the most expensive way to make a change.

When this review runs on Sonnet (`opusplan` outside plan mode), consult the advisor on the diff against the plan before `/open-pr`. On Opus or Fable the review is already the stronger model's, so skip the consult.

When the task is a tracker package, tick its items in the tracker on this branch and commit `docs: tick off <package>`; `/post-merge` reads the tracker to name the next package.

## 9. Ship

Invoke `/open-pr` rather than running its steps by hand: the skill is the checklist.

## 10. Report

Tell the user the PR is ready with the URL.
