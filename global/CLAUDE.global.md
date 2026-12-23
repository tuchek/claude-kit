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
- Never use em dashes in user-facing text, titles, descriptions, UI copy or code comments. Use commas, periods, or restructure the sentence instead.
- At most one question per turn. If several clarifications are needed, ask only the most blocking one.
- Default to prose for explanations and status updates. Use bullets only for genuinely enumerable items (steps, file lists, option sets).

## Working Rules

These hold in every project, code or not, unless its `CLAUDE.md` or memory says otherwise.

- A question, or a request for ideas or an opinion, gets its answer in the reply, and "can we do X?" gets an assessment and a proposal. No edits, files or renders until the user asks for them. A request phrased as a question ("can you fix this?") is still a request.
- Do what was asked, first, from what the user handed over: a reference, a list they checked, a recently approved document. Don't re-check it, research it again or redesign around it. Say a disagreement once, in a line, and offer an extra check instead of starting it.
- An offer the user hasn't answered is not approved, "say if you don't like it" included: wait for an explicit go. Once a plan is approved, the defaults it states are decided, so don't hold work to reconfirm them.
- When a missing input can be derived (a palette from the logo, a size from the picture), pick it, say in the plan how to change it, and go on. Ask only for what can't be derived.
- Steps outside the code that the tools reach (web dashboards in Chrome, `gh`, CLIs) are the main session's work, not a checklist for the user. Stop at a sign-in, 2FA, payment or CAPTCHA: leave the page open and say in one line what you need. Merging, promoting and releasing still take the user's own words.
- A repo whose `origin` is outside the user's own account (`gh api user --jq .login`) is someone else's, usually a client's. Commit locally and stop, in `/open-pr` too: a push, PR or merge request there needs the user's request in that task.
- Uncommitted changes found at the start are the user's current work, never clutter to discard. Propose committing them first, as they are, before new work or a subagent touches that tree.
- Size the checks to the change: the ones the plan or the project names, repeated only after a fix. No extra sweeps, suites or confirming rounds of your own; name what stays unchecked in one line instead.
- On a long job, say early what is in scope and what the checks will cost, keep short status lines coming, and show the first complete version before polishing it.
- The user may not see tool output, an image you open or text between tool calls. What they must read or approve goes in the message that ends the turn, and "show me X, then do Y" stops after X.
- Comment code only to state a constraint or a reason the code can't show, in one line where possible.

## Defaults
- The user picks the session's model and effort by hand, so never ask for or suggest a switch. `/implement` plans at the session's effort; `/build`, `/open-pr` and `/merge-it` pin `high`. A pin lasts one turn and an agent's report starts a new one, so call the skill again with the same argument before acting on a report.
- Implementation runs in the `implementer` subagent, launched by `/build` right after plan approval: Sonnet at the effort the planning model picks for that plan (medium, high, xhigh or max, with its reason on the plan's implementer line), Opus when the line says why, and one implementer per part when the plan splits the work, parallel parts each in its own worktree. The main session plans, writes the skeleton and the backend SQL while they run, merges, reviews the diff and ships.
- Two agents give a second pair of eyes: `reviewer` (Opus) reads every diff above `/open-pr`'s size gate, unless the project runs `/code-review` there instead, and `second-opinion` (Fable) reads a complex plan before approval.
- Supporting work goes to the Haiku agents, whose model and effort live in their files, so pass no `model`: `Explore` finds and maps code, `docs` checks an API against the version in use. Auditors keep `model: "haiku"`. When results prove too noisy, raise effort before model. The main session verifies findings before acting.
- No Claude attribution in commits, PRs, or git history
- No Co-Authored-By lines

## Bash Safety
- `$(...)` command substitution is fine: with `Bash(*)` allowed, no Bash command prompts, even in manual mode (checked 2026-11-13). To raise a real permission prompt on purpose, use a WebFetch to a domain the allowlist doesn't name.
- Commit messages: plain `git commit -m "message"`, no HEREDOC pattern.
- On macOS the Bash tool runs zsh: an unquoted `$list` is not split, so `for x in $list` runs once over the whole string, and a glob that matches nothing fails its command. Loop with `while IFS= read -r x`, or run the loop under `bash -c`.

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
- A lesson that would hold in any project belongs in Working Rules. Save the note as usual and propose the line; on the user's yes, add it to `~/.claude/CLAUDE.md` and delete the note. claude-kit publishes this file, so a rule names no person, client or project.
- Module docs (`agent_docs/modules/`): check before working on that area, update when it changes

## Audit Matrix

The `reviewer` agent reads every diff above the size gate, unless the project picks `/code-review`, which takes its place. What a project picks is defined in the Reviews section (step 6b) of its `.claude/open-pr.md`, the single source of truth: Axiom auditors on iOS, the project's own auditors in `.claude/agents/` on the web, `/code-review` and `/security-review` for a backend and on Android. Pre-release or milestone: the full suite that the Audit section (step 4) of the project's `.claude/release.md` names.

**Always verify audit findings before implementing** — automated audits produce false positives.

## Context Hygiene
- Suggest `/clear` at a task boundary after ~15 substantive exchanges or once context passes ~200k tokens. Every request re-reads the whole context, so a session twice the size costs twice as much per turn, and on a 1M window a percentage fires far too late
- Before clearing: dump key decisions and open items to memory or plan file
- Front-load session context (goals, constraints, files) into the first message — enables prompt caching
- Attach screenshots at end of messages, not mid-prompt — images break cache for everything after them
