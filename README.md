# claude-kit

Portable Claude Code setup: a stack-neutral project core, one sheet per stack, skill packs, and a snapshot of the global config for a new machine.

- `template/`: the core every project gets: a CLAUDE.md skeleton (`CLAUDE.template.md`) and the project's part of the shipping skills, `open-pr.md` and `release.md` (in `dot-claude/`), plus `.mcp.json` and an `agent_docs/` skeleton. Stack-specific parts are named slots that the sheets fill. The skills that read those files, `/open-pr`, `/release` and `/show-todo`, are user-level and live in `global/skills/`
- `stacks/<stack>/`: one folder per stack, `ios`, `web`, `backend` (Supabase) and `android`. `STACK.md` is the sheet, with the stack's detection, commands, slot content, tool installs and MCP entries. Beside it: the stack's format-and-lint hook, rules, agents and skills. Android is new and unproven until a live repo uses it
- `packs/`: vendored skill packs, `supabase-pentest/` and `vercel-web/`
- `global/`: snapshot of `~/.claude` (global CLAUDE.md, settings, hooks, the user-level skills in `global/skills/`, the workflow ones, `handoff` and `page-check`, and subagents in `global/agents/`) for new-machine setup. The global CLAUDE.md is stored as `global/CLAUDE.global.md`, because under its live name it would load as project instructions in any session that reads a file under `global/`; the two machine scripts map the name
- `SETUP.md`: the playbook Claude executes; humans don't need to read it
- `CLAUDE.md`: the kit's own instructions for sessions working in this repo
- `tools/`: `check.sh` checks the kit's contract, `check-project.sh` checks an installed project against it (run it in the project's root: it reads the project and writes nothing), `snapshot.sh` and `restore.sh` move the machine config between `~/.claude` and `global/`, `cold-install.sh` has a headless Claude install the kit into a scratch repo and checks the result, `test-page-check.sh` tests the `page-check` skill, `usage.py` measures token use (below)

Nothing under `template/`, `stacks/` or `packs/` is named `.claude` or `CLAUDE.md`: Claude Code loads those names from any subdirectory a session reads, so the payload is stored as `dot-claude/` and `CLAUDE.template.md` and SETUP.md maps the names when it copies.

## Use

On a new machine, install `jq`, clone the kit and run `tools/restore.sh`. It installs the global config from `global/` into `~/.claude` and never overwrites what is already there. On an account that already has its own config, `tools/restore.sh --replace` installs the whole setup and moves what it replaces to `~/.claude/backups/`; "New machine restore" in SETUP.md lists the tools and plugins to add by hand.

In a new project, tell Claude:

> Set up this project from https://github.com/tuchek/claude-kit: clone it and follow SETUP.md.

Claude clones the kit, detects the stack, copies the core and the stack's files, fills the sheet's slots into the core, fills the placeholders, installs the packs that apply, verifies the result and commits. A stack without a sheet still gets the core, with the slots resolved by judgment.

## Maintain

Machine config (workflow skills, subagents, hooks, the global CLAUDE.md, settings): a quick fix goes live in `~/.claude` first and `tools/snapshot.sh` captures it into `global/`; a reviewed change is made in `global/` and `tools/restore.sh --replace` installs it after the merge. `tools/snapshot.sh --check` lists what differs. Per-project skills, rules, hooks: improve in a live project, copy back here, re-genericize, and put each piece in its place: shared wording in `template/`, stack wording in the sheet's slot, a lesson in the stack's rules. Run `tools/check.sh` before every commit, `tools/test-page-check.sh` after a change to `page-check`, `tools/check-project.sh` in a project after changing its `.claude/` files or `CLAUDE.md`, and `tools/cold-install.sh <ios|web|backend|android>` after a change to SETUP.md's steps or to how a sheet is applied (a real run is billed, up to $5). See "Keeping the kit fresh" in SETUP.md.

## Measure

`python3 tools/usage.py [YYYY-MM-DD]` reads the local transcripts and prints where the tokens went since that date: per model, per agent type and effort, plan mode or not, the main session's time per request by effort, prompt size, cold cache writes, and every implementer run. A request's time runs from the line before it to the last line with its message id, and one of 25 minutes or more is left out. A model with no price counts as $0 and is named under the totals. When the window holds advisor calls, they are priced from their own entries in the transcript and shown as a third scope (`adv`) in the totals, with a block of their own by agent type and executor model. Each implementer run has an `adv` column. An implementer run that used Code Mode is marked `cm`, with a line comparing median requests, minutes and dollars for runs with and without it. Run it before and after a change to models, effort or context habits. Dollar figures are API list prices, a weight for comparison and not a bill.

### Trying Code Mode

Code Mode (experimental, Claude Code 2.1.323 or later) has Claude write one script that makes many tool calls, which cuts the round trips that each re-read the whole context. Nothing in this kit turns it on. Start a trial per shell with `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude` and choose "Yes, turn on Code Mode" in the dialog the session opens with: its default answer starts without it. It runs only in an interactive terminal session: a headless `claude -p` run with the switch set gets the normal tool list (checked on 2.1.332, 30 Nov 2026).

The docs say an agent with a `tools` list needs `REPL` in it to use Code Mode, so `Explore`, `reviewer`, `docs` and `second-opinion` stay out. Two things they do not say were checked in a scratch repo on 2.1.346 (12 Dec 2026), with a hook that logged every tool call:

- **Hooks matched on `Edit` or `Write` still fire.** Each call a script makes reaches PreToolUse and PostToolUse under its own name (`Read`, `Edit`, `Write`, `Bash`, `Agent`), next to one `REPL` event for the script. A PostToolUse hook with the matcher `Edit|Write` ran for an edit and for a new file, with the file in `tool_input.file_path`, so a project's format-and-lint hook needs no change.
- **An agent without a `tools` list works in Code Mode too.** The general-purpose agent, launched from a Code Mode session, made its edit through `REPL`, and the edit fired the same hooks. The implementer has no `tools` list either; it was not run itself.

The opening dialog names two limits: in auto mode the safety check reads each script once, before it runs, and not each tool call the script then makes, and Claude in Chrome and computer use are off.

Code Mode may change in any release, so repeat the check after an update, before relying on a format hook:

1. In a scratch repo, save this as `hooks.json` and start `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude --settings hooks.json`:

   ```json
   {"hooks": {
     "PreToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "jq -c '{e: .hook_event_name, t: .tool_name}' >> /tmp/codemode-hooks.jsonl"}]}],
     "PostToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "jq -c '{e: .hook_event_name, t: .tool_name}' >> /tmp/codemode-hooks.jsonl"}]}]
   }}
   ```

2. Ask it to add a line to a file, replace a word in that file and run `ls`.
3. Read `/tmp/codemode-hooks.jsonl`. `Edit` or `Write` lines mean hooks matched on those names still fire. Only `REPL` and `Bash` lines mean a script's edits skip them, so repos with a format hook stay out of Code Mode until the hook also handles `REPL`.

Then run a few `/implement` tasks with it and compare the `cm` rows of `usage.py` with the others. The `cm` mark looks for a tool call named `REPL`, the name the docs give and the hook payloads carry, and has not yet met an implementer run in Code Mode.
