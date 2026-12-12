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
- The main session runs `opusplan` at high effort: Opus 5.5 in plan mode, Sonnet 5.5 outside it. Opus is the advisor for the Sonnet half: `/implement` step 8 consults it on the diff when the review runs on Sonnet. On Opus or Fable the session consults it only where a skill says so (autopilot's gate), because each call re-reads the whole conversation uncached at the advisor's input price. A complex plan also goes to the `second-opinion` agent on Fable. When Fable 5.5 ships, planning moves to Fable.
- Implementation runs in the `implementer` subagent, launched right after plan approval: Sonnet 5.5 at the effort the planning model picks for that plan (medium, high, xhigh or max, with its reason on the plan's implementer line), Opus 5.5 when the line says why, and one implementer per part when the plan splits the work, parallel parts each in its own worktree (`/implement` steps 4 and 5). It consults the advisor only when stuck on the same error twice. The main session plans, writes the skeleton and the backend SQL while they run, merges, reviews the diff and ships, and never asks for or suggests a model switch.
- Supporting work goes to the Haiku agents, whose model and effort live in their files, so pass no `model`: `Explore` finds and maps code, `tests` runs the approved commands when a run is slow or long, `docs` checks an API against the version in use. Auditors keep `model: "haiku"`. When results prove too noisy, raise effort before model. The main session verifies findings before acting.
- No Claude attribution in commits, PRs, or git history
- No Co-Authored-By lines

## Bash Safety
- `$(...)` command substitution is fine: with `Bash(*)` allowed, no Bash command prompts, even in manual mode (checked 2026-11-13). To raise a real permission prompt on purpose, use a WebFetch to a domain the allowlist doesn't name.
- Commit messages: plain `git commit -m "message"`, no HEREDOC pattern.

## Session Start

1. Status scan (branch, uncommitted changes, open PRs) is auto-injected by the SessionStart hook — do NOT re-run those commands; only run git/gh manually if the hook output is missing
2. Check `memory/MEMORY.md` and project `CLAUDE.md` for context
3. Report findings to user and ask what to work on — don't auto-resume

## Workflow

Applies to code projects. A project CLAUDE.md that defines its own commit/push flow (e.g. a knowledge-base repo committing to main) overrides this section.

### Start
1. **Status scan** (see Session Start above)
2. **Invoke the pre-plan skill(s)** the project CLAUDE.md lists (Axiom routers for iOS, web skills for Next.js) before planning or implementing:
   - Invoke the SINGLE most relevant skill BEFORE writing the plan or code
   - Invoke a second only if the first explicitly cross-links to it — loading several up-front wastes tokens

### Build
3. **Read existing code** before modifying — understand patterns before suggesting changes
4. **Branch off the integration branch** (the branch the project CLAUDE.md's "PRs target" line names) with prefix matching work type:
   - `feature/` — new functionality
   - `fix/` — bug fixes
   - `release/` — release prep
   - `chore/` — maintenance, config, tooling
   - `refactor/` — code restructuring
5. **Plan if non-trivial** (touching 3+ files, changing architecture, or introducing a new pattern): use plan mode (plan mode owns the plan file location), get user approval before coding. Otherwise straight to PR.
6. **Implement in small logical commits** (one commit per logical unit — not one giant commit)

### Ship
7. **Invoke `/open-pr`** — handles lint, build, test, audits, docs, push, PR creation, and the changelog line

### After Merge
8. **Invoke `/post-merge`** — syncs branches, prunes the TODO, updates memory, names what's next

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

Auditor selection (which auditors or reviews run for which file types) is defined in the Reviews section (step 6b) of each project's `.claude/open-pr.md`, the single source of truth: Axiom auditors on iOS, the project's own auditors in `.claude/agents/` on the web, `/code-review` and `/security-review` for a backend and on Android. Pre-release or milestone: the full suite that the Audit section (step 4) of the project's `.claude/release.md` names.

**Always verify audit findings before implementing** — automated audits produce false positives.

## Context Hygiene
- Suggest `/clear` at a task boundary after ~15 substantive exchanges or once context passes ~200k tokens. Every request re-reads the whole context, so a session twice the size costs twice as much per turn, and on a 1M window a percentage fires far too late
- Before clearing: dump key decisions and open items to memory or plan file
- Front-load session context (goals, constraints, files) into the first message — enables prompt caching
- Attach screenshots at end of messages, not mid-prompt — images break cache for everything after them
