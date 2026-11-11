# CLAUDE.md — {{PROJECT_NAME}}

## What
[kit: one paragraph — what the product is, who it's for, frontend/backend stack, sibling repos if any.]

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
[kit: replace with this product's non-negotiables. Pulse's, kept as the shape to copy:]
- Never assume small-scale data. Always design for production volumes.
- Always choose server-side aggregation over client-side computation.
- Never use "works for now" as justification for a scale shortcut.

## How to work
Follow the global workflow in `~/.claude/CLAUDE.md`. Project-specific additions:
- **Check sibling repos for existing implementations before planning features** [kit: multi-repo workspaces only]
- **PRs target `{{DEFAULT_BRANCH}}`** — always use `gh pr create --base {{DEFAULT_BRANCH}}`
- **Update project state**: CHANGELOG and doc updates ride in the PR via `/open-pr`; `/post-merge` syncs, prunes the TODO, and updates `memory/MEMORY.md`
- **TODO**: lives at `{{TODO_PATH}}` — update the `{{TODO_SECTION}}` section there

## Skills to invoke before planning
[kit: list this stack's pre-plan skills, one per area (Axiom routers for iOS, web skills for Next.js); the global `/implement` reads this section. One skill; a second only if the first cross-links to it.]

| Area | Skill |
|------|-------|
| | |

## Autonomy
Git operations, builds, tests, and audits are fully autonomous in this project. Do NOT ask permission to commit, push, create branches, run tests, or create/edit files. Work continuously from branch creation through PR opening, then report back.

**Only ping the user when:**
- PR is open and ready for review
- Architectural decision needs input (multiple valid approaches, cross-module impact)
- Something is genuinely blocked
- Plan approval needed (non-trivial tasks)

**Do NOT ask:** "Should I commit/push/test/create the branch?" — just do it.

**When work is done:** Use `/open-pr` to run the full pre-PR workflow (audits, build, self-review, push, create PR).

## Architecture
Architecture rules live in `.claude/rules/*.md` (auto-loaded as project instructions). Add one rules file per layer (views, state, services, tests) and append lessons as they emerge — short, pattern-shaped entries.

## Conventions
[kit: fill with stack conventions a fresh session must know — naming, localization, build settings, file headers. Delete what doesn't apply.]

## Context Management
- When to clear or compact is set once, in the global `~/.claude/CLAUDE.md` (Context Hygiene); don't restate a threshold here.
- Use sub-agents (Explore, Plan) to offload research without bloating the main context.
- These CLAUDE.md files are living docs — when a new mistake pattern emerges, add it to the relevant file.

## TODO annotations
- `TODO(0)`: Critical — never merge
- `TODO(1)`: High — architectural flaw, major bug
- `TODO(2)`: Medium — minor bug, missing feature
- `TODO(3)`: Low — polish, tests, docs
- `TODO(4)`: Question / needs investigation

## Release Workflow
[kit: iOS-flavored — adapt versioning source and distribution steps for other stacks, or delete and rely on /release]
- Semantic versioning `MAJOR.MINOR.PATCH`; tag releases on `main`: `git tag vX.Y.Z`
- `{{DEFAULT_BRANCH}}` → `main` merge criteria: all TODO(0)/TODO(1) resolved, full test suite passes, full audit suite passes, `CHANGELOG.md` `[Unreleased]` moved to a versioned heading
- Use `/release` to run the gated promotion

## Code Quality Tools
[kit: the shipped hook and this wording are Swift (SwiftFormat + SwiftLint); swap the tools for this stack and keep the facts about how a hook runs]
- **SwiftFormat**: the `PostToolUse` hook in `.claude/settings.json` formats each `.swift` file written with Edit or Write. A hook gets the edited path as JSON on stdin (`tool_input.file_path`); Claude Code sets no `$CLAUDE_FILE_PATHS`, and a hook that loops over it never runs. Bash edits (`sed`, heredocs) skip the hook, so edit Swift files with Edit or Write. A changed hook applies to the running session. `/open-pr` checks the changed files with `swiftformat --lint`, which catches a hook that stopped running
- **SwiftLint**: the same hook then lints the file with `--strict --force-exclude` and exits 2 on a violation, which hands the violations to Claude. `allow_zero_lintable_files: true` in `.swiftlint.yml` keeps a file on its `excluded:` list from failing the hook with "No lintable files found". `/open-pr` lints changed files with `--force-exclude` so the exclusions hold. Never suppress rules with `// swiftlint:disable`, fix the underlying code instead
- **CI**: [kit: describe what CI runs and on which branches]
