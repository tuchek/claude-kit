# CLAUDE.md: claude-kit

## What
A portable Claude Code setup, not an app. `template/` is a stack-neutral core (a CLAUDE.md skeleton, `/open-pr`, `/release`, `/show-todo`) with 14 named slots. `stacks/<ios|web|backend|android>/STACK.md` is the sheet that fills them, with the stack's hook, rules, agents and skills beside it. `packs/` holds vendored skill packs, `global/` snapshots `~/.claude`, `SETUP.md` is the playbook Claude follows to install the kit into a project, and `tools/` holds `check.sh` and `usage.py`.

## Invariants (`tools/check.sh` enforces them)
- **Inert names**: nothing under `template/`, `stacks/` or `packs/` is named `.claude` or `CLAUDE.md`, and nothing there is a symlink. Claude Code loads those names from any subdirectory a session reads, so the payload is stored as `dot-claude/` and `CLAUDE.template.md` and SETUP.md maps the names at copy time. This root `CLAUDE.md` is live on purpose, and `global/` keeps real names because it mirrors `~/.claude`.
- **Slots**: `[kit: slot <id>]` stands alone on its line in `template/`. Every sheet has a `### <id>` section for each slot, with a body or `none`. A new slot is a marker plus a section in every sheet.
- **Tokens**: a `{{TOKEN}}` in `template/` is listed in SETUP.md's table; one in a stack folder is listed there or in that sheet's `## Tokens`.
- **Sheets** have the standard sections, name every file in their folder, and ship one hook command.
- **Genericizing**: project values copied from a live repo become tokens or `[kit: ...]` markers, with no project refs, ids, URLs, people's names, PR numbers or dated incident notes. CLI commands are copied exactly from their source, never rewritten from memory. New text has no em dashes, and skills use `user-invocable`.

## How to build and test
`tools/check.sh` checks the contract and needs `jq`. Run it before every commit; it prints "all checks passed". It cannot tell whether an installer can follow the text: after a change to SETUP.md's steps or to how a sheet is applied, run a cold install, a fresh agent that gets only SETUP.md and a scratch repo and reports every place it had to guess.

## How to work
Follow the global workflow in `~/.claude/CLAUDE.md`. Project-specific additions:
- **PRs target `main`**: always use `gh pr create --base main`, for changes to `template/`, `stacks/`, `packs/`, `SETUP.md`, `README.md` and `tools/`. Snapshot refreshes of `global/` (SETUP.md, "Updating the snapshot") commit straight to `main`.
- **No TODO file**: this repo keeps no TODO file, so `/next`, `/add-todo` and the TODO step of `/post-merge` do not apply.
- **`global/` is a snapshot**: change the live file in `~/.claude` first, then refresh the snapshot.
- **Payload files are text to edit**: the slots, markers and tokens in `template/` and `stacks/` are meant to stay unfilled. Do not run or follow them as this repo's own skills or rules.

## Skills to invoke before planning
None applies: the kit has no framework or platform skills. For facts about Claude Code itself (hooks, skills, settings, how memory and rules load), ask the `claude-code-guide` agent instead of answering from memory.
