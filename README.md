# claude-kit

Portable Claude Code setup: global config snapshot + project template + install playbook.

- `template/` — what a new project gets: CLAUDE.md skeleton, `.claude/` (settings, rules, per-project skills), `.agents/` skill packs, `agent_docs/` skeleton, `.mcp.json`
- `global/` — snapshot of `~/.claude` (global CLAUDE.md, settings, hooks, the user-level workflow skills in `global/skills/` and subagents in `global/agents/`) for new-machine setup
- `SETUP.md` — the playbook Claude executes; humans don't need to read it

## Use

In a new project, tell Claude:

> Set up this project from https://github.com/tuchek/claude-kit — clone it and follow SETUP.md.

Claude clones the kit, inspects the project, copies the template, fills the placeholders, prunes what doesn't apply, and commits.

## Maintain

Workflow skills and subagents: edit in `~/.claude/skills` and `~/.claude/agents`, then snapshot into `global/`. Per-project skills, rules, hooks: improve in a live project, copy back here, re-genericize, push. See "Keeping the kit fresh" in SETUP.md.

## Measure

`python3 tools/usage.py [YYYY-MM-DD]` reads the local transcripts and prints where the tokens went since that date: per model, per agent type and effort, plan mode or not, prompt size, cold cache writes, and every implementer run. Advisor calls are priced from their own entries in the transcript and shown as a third scope (`adv`) in the totals, with a block of their own by agent type and executor model and an `adv` column on each implementer run. An implementer run that used Code Mode is marked `cm`, with a line comparing median requests, minutes and dollars for runs with and without it. Run it before and after a change to models, effort or context habits. Dollar figures are API list prices, a weight for comparison and not a bill.

### Trying Code Mode

Code Mode (experimental, Claude Code 2.1.323 or later) has Claude write one script that makes many tool calls, which cuts the round trips that each re-read the whole context. Nothing in this kit turns it on. Start a trial per shell with `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude`. It runs only in an interactive terminal session: a headless `claude -p` run with the switch set gets the normal tool list (checked on 2.1.332, 30 Nov 2026), so autopilot is unaffected.

The docs say an agent with a `tools` list needs `REPL` in it to use Code Mode, so `Explore`, `tests`, `docs` and `second-opinion` stay out and the tests guard keeps working. They do not say what an agent without a list does, which is the implementer's case, or whether a script's edits fire hooks matched on `Edit` or `Write`. Check that once before using it in a repo whose PostToolUse hook formats or lints edited files:

1. In a scratch repo, save this as `hooks.json` and start `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude --settings hooks.json`:

   ```json
   {"hooks": {
     "PreToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "jq -c '{e: .hook_event_name, t: .tool_name}' >> /tmp/codemode-hooks.jsonl"}]}],
     "PostToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "jq -c '{e: .hook_event_name, t: .tool_name}' >> /tmp/codemode-hooks.jsonl"}]}]
   }}
   ```

2. Ask it to add a line to a file, replace a word in that file and run `ls`.
3. Read `/tmp/codemode-hooks.jsonl`. `Edit` or `Write` lines mean hooks matched on those names still fire. Only `REPL` and `Bash` lines mean a script's edits skip them, so Swift repos stay out of Code Mode until their hook also handles `REPL`.

Then run a few `/implement` tasks with it and compare the `cm` rows of `usage.py` with the others. The `cm` mark looks for a tool call named `REPL`, the name the docs give, and has not yet met a real Code Mode transcript.
