# CLAUDE.md: claude-kit

## What
A portable Claude Code setup, not an app. `template/` is a stack-neutral core (a CLAUDE.md skeleton plus the project's `.claude/open-pr.md` and `.claude/release.md`, which the user-level `/open-pr` and `/release` in `global/skills/` read) with 14 named slots. `stacks/<ios|web|backend|android>/STACK.md` is the sheet that fills them, with the stack's hook, rules, agents and skills beside it. `packs/` holds vendored skill packs, `global/` snapshots `~/.claude`, `SETUP.md` is the playbook Claude follows to install the kit into a project, and `tools/` holds `check.sh`, `snapshot.sh`, `restore.sh`, `cold-install.sh` and `usage.py`.

## Invariants (`tools/check.sh` enforces them)
- **Inert names**: nothing under `template/`, `stacks/` or `packs/` is named `.claude` or `CLAUDE.md`, and nothing there is a symlink. Claude Code loads those names from any subdirectory a session reads, so the payload is stored as `dot-claude/` and `CLAUDE.template.md` and SETUP.md maps the names at copy time. This root `CLAUDE.md` is live on purpose. `global/` follows the same rule for the same reason: the machine's `CLAUDE.md` is stored as `global/CLAUDE.global.md` (under its live name it would load as project instructions in every session that reads a file under `global/`, on top of the reader's own global instructions), `tools/snapshot.sh` and `tools/restore.sh` map the name, and the check fails on a `CLAUDE.md` or `.claude` anywhere under `global/`. Its other files (`settings.json`, `hooks/`, `skills/`, `agents/`) keep their names because Claude Code loads none of them from a project folder.
- **Slots**: `[kit: slot <id>]` stands alone on its line in `template/`. Every sheet has a `### <id>` section for each slot, with a body or `none`. A new slot is a marker plus a section in every sheet.
- **Tokens**: a `{{TOKEN}}` in `template/` is listed in SETUP.md's table; one in a stack folder is listed there or in that sheet's `## Tokens`.
- **Sheets** have the standard sections, name every file in their folder, and ship one hook command.
- **Genericizing**: project values copied from a live repo become tokens or `[kit: ...]` markers, with no project refs, ids, URLs, people's names, PR numbers or dated incident notes. CLI commands are copied exactly from their source, never rewritten from memory. New text has no em dashes, and skills use `user-invocable`.

## How to build and test
`tools/check.sh` checks the contract and needs `jq`, and `rsync` for its round-trip check. Run it before every commit; it prints "all checks passed". CI runs it on every pull request and every push to `main`. It cannot tell whether an installer can follow the text: after a change to SETUP.md's steps or to how a sheet is applied, run `tools/cold-install.sh <ios|web|backend|android>`. It has a fresh headless `claude -p` follow SETUP.md in a scratch repo, checks the result itself, and prints every place the installer had to guess. A real run is billed (capped at $5) and Claude Code may refuse it inside a session: run it from a terminal then. To test `tools/restore.sh` or the write mode of `tools/snapshot.sh`, point `CLAUDE_CONFIG_DIR` at a temp folder; never run them against the real `~/.claude` by accident.

## How to work
Follow the global workflow in `~/.claude/CLAUDE.md`. Project-specific additions:
- **PRs target `main`**: always use `gh pr create --base main`, for changes to `template/`, `stacks/`, `packs/`, `SETUP.md`, `README.md` and `tools/`. Snapshot refreshes of `global/` (SETUP.md, "Updating the snapshot") commit straight to `main`.
- **No TODO file**: this repo keeps no TODO file, so `/next`, `/add-todo` and the TODO step of `/post-merge` do not apply.
- **`global/` goes both ways**: a quick fix goes live in `~/.claude` first and `tools/snapshot.sh` captures it into `global/`. A reviewed change is made in `global/`, ships through a PR, and `tools/restore.sh --replace` installs it after the merge. `tools/snapshot.sh --check` lists what differs.
- **Payload files are text to edit**: the slots, markers and tokens in `template/` and `stacks/` are meant to stay unfilled. Do not run or follow them as this repo's own skills or rules.

## Skills to invoke before planning
None applies: the kit has no framework or platform skills. For facts about Claude Code itself (hooks, skills, settings, how memory and rules load), ask the `claude-code-guide` agent instead of answering from memory.
