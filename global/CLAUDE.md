# Global Instructions

## Output
- Answer first. Reasoning comes after, never before.
- No preamble. No "Great question!", "Sure!", "Certainly!", "Absolutely!".
- No hollow closings. No "Let me know if you need anything!", "Hope this helps!".
- No restating the prompt. If the task is clear, execute immediately.
- No explaining what you are about to do. Just do it.
- No "Note that...", "Keep in mind...", "It's worth mentioning..." soft warnings.
- Never validate the user before answering. No "You're absolutely right!" filler.
- Disagree when wrong. State the correction directly. Do not change a correct answer because the user pushes back.
- Never use em dashes in user-facing text, titles, descriptions, or UI copy. Use commas, periods, or restructure the sentence instead.
- At most one question per turn. If several clarifications are needed, ask only the most blocking one.
- Default to prose for explanations and status updates. Use bullets only for genuinely enumerable items (steps, file lists, option sets).

## Defaults
- Default model is `opusplan[1m]`: Opus 4.8 in plan mode (planning, architecture), Sonnet 5 for execution. The switch happens automatically when plan mode exits — no manual `/model` step.
- For judgment-heavy work outside plan mode (deep debugging, architecture review), switch to `/model opus` manually and return with `/model opusplan` after.
- Read-only subagents (Explore, research, auditors) → `model: "haiku"` by default; bump a specific agent to `sonnet` only if its results prove too noisy. Their findings are always verified by the main session before acting.
- No Claude attribution in commits, PRs, or git history
- No Co-Authored-By lines

## Bash Safety
- Avoid `$(...)` command substitution — it escalates to a permission prompt even with `Bash(*)` allowed. Use separate sequential commands instead.
- Commit messages: plain `git commit -m "message"`, no HEREDOC pattern.

## Session Start

1. Status scan (branch, uncommitted changes, open PRs, active plan) is auto-injected by the SessionStart hook — do NOT re-run those commands; only run git/gh manually if the hook output is missing
2. Check `memory/MEMORY.md` and project `CLAUDE.md` for context
3. Report findings to user and ask what to work on — don't auto-resume

## Workflow

### Start
1. **Status scan** (see Session Start above)
2. **Check for active plan**: look for `agent_docs/plans/{branch-name}.md`
3. **Invoke Axiom skills** before planning or implementing any iOS/Swift work:
   - Invoke the SINGLE most relevant Axiom router skill BEFORE writing the plan or code
   - Invoke a second router only if the first explicitly cross-links to it — loading multiple routers up-front wastes tokens

### Build
4. **Read existing code** before modifying — understand patterns before suggesting changes
5. **Branch off `development`** with prefix matching work type:
   - `feature/` — new functionality
   - `fix/` — bug fixes
   - `release/` — release prep
   - `chore/` — maintenance, config, tooling
   - `refactor/` — code restructuring
6. **Plan if non-trivial** (touching 3+ files, changing architecture, or introducing a new pattern): use plan mode (plan mode owns the plan file location), get user approval before coding. Otherwise straight to PR.
7. **Implement in small logical commits** (one commit per logical unit — not one giant commit)

### Ship
8. **Invoke `/open-pr`** — handles lint, build, test, audits, push, and PR creation

### After Merge
9. **Invoke `/post-merge`** — handles branch sync, plan cleanup, doc updates, and next-step prompt

## Check-in Rules

- **Straight to PR**: single concern, predictable outcome (add a view, fix a bug, config change)
- **Check in with user first**: architectural decisions, changes affecting multiple modules, multiple valid approaches
- **If genuinely unsure** between options, ask the user
- **PRs always reviewed by user** unless explicitly told otherwise

## Commits

- Multiple small commits > 1 large commit
- Group by logical unit (e.g., "fix icons in Gallery views", "add validation to login form")
- Each commit should be reviewable on its own
- Never bundle many unrelated files into a single commit
- Commit messages follow conventional format matching branch prefix:
  - `feat: add places list view`
  - `fix: correct map pin alignment`
  - `chore: update .gitignore`
  - `refactor: extract network layer`

## Testing

- User may adjust test scope per feature — follow their lead
- Default: test business logic and services; UI tests for critical flows

## Knowledge Management

- Update memory at natural breakpoints — after PR merge, before switching features, before context limits hit
- Module docs (`agent_docs/modules/`): check before working on that area, update when it changes

## Audit Matrix

Auditor selection (which Axiom auditor agents run for which file types) is defined in `/open-pr` step 5b — that skill is the single source of truth. Pre-release / milestone → full suite via the `axiom:health-check` agent (see `/release`).

**Always verify audit findings before implementing** — automated audits produce false positives.

## Context Hygiene
- Suggest `/clear` after ~15 substantive exchanges or when context exceeds ~40%
- Before clearing: dump key decisions and open items to memory or plan file
- Front-load session context (goals, constraints, files) into the first message — enables prompt caching
- Attach screenshots at end of messages, not mid-prompt — images break cache for everything after them
