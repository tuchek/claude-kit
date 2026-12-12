# CLAUDE.md: {{PROJECT_NAME}}

## What
[kit: one paragraph: what the product is, who it's for, the stack, sibling repos if any.]

## How to build
```
{{BUILD_CMD}}
```

## How to test
```
{{TEST_CMD}}
```
The `tests` agent runs only the commands in `.claude/test-commands`, so keep the two in step.

## How to lint
```
{{LINT_CMD}}
```

## Backend
[kit: delete this section unless there is a companion backend repo]
Migrations, edge functions, and data scripts live in `{{BACKEND_REPO}}` (sibling repo). Schema changes happen there first, then models are updated here.

## Design constraints
[kit: replace with this product's non-negotiables, or delete the section when the project states none. These three show the shape to copy:]
- Never assume small-scale data. Always design for production volumes.
- Always choose server-side aggregation over client-side computation.
- Never use "works for now" as justification for a scale shortcut.

## How to work
Follow the global workflow in `~/.claude/CLAUDE.md`. Project-specific additions:
- **Check sibling repos for existing implementations before planning features** [kit: multi-repo workspaces only]
- **PRs target `{{DEFAULT_BRANCH}}`**: always use `gh pr create --base {{DEFAULT_BRANCH}}`
- **Update project state**: CHANGELOG and doc updates ride in the PR via `/open-pr`; `/post-merge` syncs, prunes the TODO, and updates the project memory
- **TODO**: lives at `{{TODO_PATH}}`, update the `{{TODO_SECTION}}` section there
- **Shipping**: `/open-pr` and `/release` are user-level skills. This project's steps for them are in `.claude/open-pr.md` and, when the project releases, `.claude/release.md`: change a command, auditor or checklist there, not in the skill

## Skills to invoke before planning
[kit: slot claude.pre-plan]

## Autonomy
Git operations, builds, tests, and reviews are fully autonomous in this project. Do NOT ask permission to commit, push, create branches, run tests, or create/edit files. Work continuously from branch creation through PR opening, then report back.

**Only ping the user when:**
- PR is open and ready for review
- Architectural decision needs input (multiple valid approaches, cross-module impact)
- Something is genuinely blocked
- Plan approval needed (non-trivial tasks)

**Do NOT ask:** "Should I commit/push/test/create the branch?" Just do it.

**When work is done:** Use `/open-pr` to run the full pre-PR workflow (lint, build, test, reviews, push, create PR).

## Architecture
Architecture rules live in `.claude/rules/*.md` (auto-loaded as project instructions). Add one rules file per layer or area of the code and append lessons as they emerge, as short, pattern-shaped entries. Module docs go in `agent_docs/modules/`, one file per area (key files, structure, data flow).

## Conventions
[kit: slot claude.conventions]
[kit: add what else a fresh session must know: naming, localization, build settings, file headers. Delete what doesn't apply.]

## Context Management
- When to clear or compact is set once, in the global `~/.claude/CLAUDE.md` (Context Hygiene); don't restate a threshold here.
- Use sub-agents (Explore, Plan) to offload research without bloating the main context.
- These CLAUDE.md files are living docs. When a new mistake pattern emerges, add it to the relevant file.

## TODO annotations
- `TODO(0)`: Critical, never merge
- `TODO(1)`: High, architectural flaw, major bug
- `TODO(2)`: Medium, minor bug, missing feature
- `TODO(3)`: Low, polish, tests, docs
- `TODO(4)`: Question / needs investigation

## Release Workflow
[kit: delete this section when `.claude/release.md` is absent]
Releases run through `/release`. The version source, the audit suite and the distribution checklist live in `.claude/release.md`; the gates and their order are the skill's.

## Code Quality Tools
[kit: slot claude.quality]
- **CI**: [kit: describe what CI runs and on which branches]
