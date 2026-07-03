---
name: implement
description: Use when starting any non-trivial implementation task in {{PROJECT_NAME}} (feature, fix, refactor) that needs the full quality workflow
user_invocable: true
---

# Implement Workflow

Run these steps in order for every implementation task. Do NOT skip steps — even for "simple" changes.

## Plan Mode Is Mandatory

`/implement` always enters plan mode in step 4 and waits for user approval before any code is written. There is no escape hatch — no "this looks small", no "obvious fix", no "the user already described it clearly". If a task is genuinely a one-line typo or modifier swap, the user should describe the change directly, not invoke `/implement`. Invoking `/implement` is itself a signal that the work is non-trivial and requires a plan.

Skipping plan mode produced rework, missed edge cases, and quality regressions. The plan is the quality gate, not a formality.

## File Reference

All paths relative to repo root:

| File | Path |
|------|------|
| Rules | `.claude/rules/*.md` |
| Feature specs | `agent_docs/features/<name>.md` |
| Architecture module doc | `agent_docs/modules/` |
| Backend repo | `{{BACKEND_REPO}}` [kit: delete row if no companion backend] |

[kit: at setup, add rows for this project's key files — DI container, router/navigation, sample data, package manifest, etc.]

## 1. Understand the Task

- Read the task description (plan file, user message, TODO item)
- Identify which files will likely be touched
- Classify: views? ViewModel/state? Service? Model? Tests?
- **Backend scope** [kit: companion-backend projects only]: Does this feature need new/modified backend tables, policies, or functions? If yes, the backend work is part of this implementation — not a follow-up

## 2. Invoke Guidance Skills

[kit: the table below is the iOS (Axiom) version — replace with the stack's guidance skills, or delete the step if none exist]

**This is mandatory for ALL iOS/Swift work — no exceptions.**

Based on what you identified in step 1, invoke the **single most relevant** Axiom router skill BEFORE writing any code:

| Area | Axiom Skill |
|------|-------------|
| SwiftUI views, layout, navigation, animations | `axiom:axiom-swiftui` |
| ViewModels / async / actors | `axiom:axiom-concurrency` |
| Data / persistence / Codable | `axiom:axiom-data` |
| Networking / API calls | `axiom:axiom-networking` |
| Testing | `axiom:axiom-testing` |
| Location / MapKit | `axiom:axiom-location` |
| System integration (widgets, push, background tasks, IAP) | `axiom:axiom-integration` |
| Performance / memory | `axiom:axiom-performance` |

Routers cross-link to siblings if the task overlaps — invoke a second router only if the first explicitly tells you to. Loading multiple routers up-front is the single biggest token waste in this skill.

Note what you learned from the skill — apply it during implementation.

## 3. Read Existing Code

- Read every file you plan to modify
- Read additional files only if you genuinely need their patterns to make a decision — don't pre-load "related" files speculatively
- Architecture rules in `.claude/rules/*.md` auto-load as project instructions; do NOT re-read them
- Consult the architecture module doc only when the task touches architecture-level concerns (managers, DI container, navigation graph)

## 4. Plan (Mandatory)

- **Enter plan mode via `EnterPlanMode`. No exceptions.** This step runs every time `/implement` is invoked.
- The plan file is created by `EnterPlanMode` at its own path — do NOT also write to `agent_docs/plans/`
- The plan must cover, at minimum:
  - **Files to create / modify** — explicit list with brief intent per file
  - **Data flow** — how the change moves through models → services → managers → views (or the relevant subset)
  - **Risks and edge cases** — empty/loading/error states, accessibility, localization, concurrency
  - **Test strategy** — what new tests are added, what existing tests need updating
- **If backend work was identified in step 1** [kit: companion-backend projects only], the plan must include a "Backend" section covering:
  - Migration(s) — table schema, columns, constraints, indexes
  - Access policies — who can read/write what
  - Server-side functions — if the feature needs server-side logic
  - Live service implementation — the real service class replacing the mock, in this repo
  - Migration file path: created in `{{BACKEND_REPO}}` via its own workflow
- Backend and client steps should be interleaved logically (e.g., schema first, then model, then service, then views) — not "all backend then all client"
- **Wait for explicit user approval before exiting plan mode.** Do not start coding until the user accepts the plan or requests revisions you then incorporate.

## 4.5. Model Routing (Automatic)

The `opusplan` default handles model routing: plan mode (step 4) runs on the planning model; exiting plan mode switches execution to the implementation model automatically. No manual `/model` step — proceed straight to step 5 after approval.

### Escape Hatch (Quality Guardrail)

During implementation (steps 5-7), if any of these occur, **stop and end the turn** — ask the user to run `/model opus` before continuing (and `/model opusplan` once the hard part is resolved):

- Repeated build or test failures: 3+ attempts on the same error without progress
- An architectural question the plan doesn't answer
- A design decision with cross-module impact

Routine fixes (typos, missing imports, simple test updates, known false positives) do NOT qualify — keep going. The escape hatch routes judgment-heavy moments to the strong model; it is not a license to bounce models on every hiccup (each switch rebuilds the prompt cache).

## 5. Branch and Implement

- Branch off `{{DEFAULT_BRANCH}}` with the correct prefix (`feature/`, `fix/`, `chore/`, `refactor/`)
- Implement in small logical commits (one per logical unit)
- Follow patterns from guidance skills and existing code
- **When changing a service protocol or manager init signature**: search test files for all callers and update them too
- [kit: SPM dual-runner projects only] **When adding new source files used by tests**: add the path to `Package.swift` `sources:` array

## 6. Backend Migrations

[kit: delete unless there is a companion backend repo]

If the feature needs backend changes (new tables, columns, policies, functions):

1. Create the migration in `{{BACKEND_REPO}}` using its own migration workflow
2. Verify the migration is applied (not just created as a file)
3. Return here for the client model/service changes

## 7. Ship — Invoke /open-pr

When implementation is complete, invoke `/open-pr` to run the full Ship phase:
- Lint (zero warnings/errors)
- Build
- Test
- Targeted audits (per Audit Matrix)
- Push and create PR

**Do NOT manually run these steps — use `/open-pr` so nothing gets skipped.**

## 8. Report

Tell the user the PR is ready with the URL.
