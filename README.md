# claude-kit

Portable Claude Code setup: global config snapshot + project template + install playbook.

- `template/` — what a new project gets: CLAUDE.md skeleton, `.claude/` (settings, rules, per-project skills), `.agents/` skill packs, `agent_docs/` skeleton, `.mcp.json`
- `global/` — snapshot of `~/.claude` (global CLAUDE.md, settings, hooks, statusline, commands, the user-level workflow skills in `global/skills/` and subagents in `global/agents/`) for new-machine setup
- `SETUP.md` — the playbook Claude executes; humans don't need to read it

## Use

In a new project, tell Claude:

> Set up this project from https://github.com/tuchek/claude-kit — clone it and follow SETUP.md.

Claude clones the kit, inspects the project, copies the template, fills the placeholders, prunes what doesn't apply, and commits.

## Maintain

Workflow skills and subagents: edit in `~/.claude/skills` and `~/.claude/agents`, then snapshot into `global/`. Per-project skills, rules, hooks: improve in a live project, copy back here, re-genericize, push. See "Keeping the kit fresh" in SETUP.md.
