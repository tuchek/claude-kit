# SETUP.md — claude-kit install playbook

This file is written for Claude, not humans. You (Claude) are installing this kit into a target project. Follow the steps in order. The user invokes this by saying something like: "Set up this project from <kit-repo-url>."

## Layout

- `template/` — copied INTO a target project (project-level Claude config)
- `global/` — NOT copied per project; it is a snapshot of `~/.claude` for setting up a new machine (see "New machine restore" at the bottom)
- `global/skills/` — the eight user-level workflow skills (`implement`, `autopilot`, `merge-it`, `post-merge`, `push`, `next`, `fix-audits`, `add-todo`). Installed once per machine into `~/.claude/skills/`, never copied per project; each reads the integration branch, TODO path/section, commands and pre-plan skills from the project's CLAUDE.md
- `global/agents/`: user-level subagents (five), installed into `~/.claude/agents/`. `implementer` (Sonnet 5.5) writes the code after `/implement`'s plan approval, at the effort the planning model names on the plan's implementer line (medium, high, xhigh or max), which `/implement` passes as the Agent tool's `effort` at launch. It consults the advisor only when stuck on the same error twice; `Explore`, `tests` and `docs` never do. `Explore` (replaces the built-in), `tests` and `docs` run on Haiku; `second-opinion` reviews complex plans on Fable. `tests` needs `~/.claude/hooks/tests-guard.sh` (in `global/hooks/`), which limits its Bash to the repo's `.claude/test-commands`

## 0. Preconditions

- The target project repo exists and is git-initialized; you are in its root.
- The kit is cloned somewhere readable (scratchpad is fine).

## 1. Inspect the target project

Detect as much as possible before asking anything:

- **Stack**: look for `Package.swift`/`*.xcodeproj` (iOS/Swift), `package.json` (web), `pyproject.toml`, etc.
- **Build / test / lint commands**: from the project's manifest, scripts, or CI config.
- **Default/integration branch**: `git branch -a` — is there a `development` branch, or is `main` the only branch? If only `main` exists, ask whether to create `development` (the workflows assume feature branches merge to an integration branch that periodically promotes to `main`).
- **Workspace shape**: single repo, or a multi-repo workspace with siblings (backend, web, android)?

Ask the user ONLY what you cannot detect, in one message:
- Where the shared TODO lives (repo-root `TODO.md`, or a parent-folder `../TODO.md` shared across sibling repos)
- Supabase project ref, if the project uses Supabase
- Companion backend repo path, if any

## 2. Copy

From the kit checkout into the project root:

| Source | Destination | Notes |
|---|---|---|
| `template/CLAUDE.md` | `./CLAUDE.md` | If one already exists, MERGE the kit skeleton into it instead of overwriting |
| `template/.claude/settings.json` | `./.claude/settings.json` | Hook command is Swift-specific — see step 4 |
| `template/.claude/test-commands` | `./.claude/test-commands` | Approved commands for the `tests` agent, one per line, run exactly as written; filled from `{{TEST_CMD}}` (step 3). For each runner that takes a test filter, add a variant with one `<filter>` placeholder, which takes one test name, suite or path and no other arguments: `swift test --filter <filter>`, an xcodebuild line ending `-only-testing:<filter>`, `npm run test -- <filter>`, `./gradlew test --tests <filter>` |
| `template/.claude/rules/` | `./.claude/rules/` | Swift/SwiftUI lesson files — only for Swift projects; otherwise create an empty `rules/` dir |
| `template/.claude/skills/` | `./.claude/skills/` | Per-project skills only (`open-pr`, `release`, `show-todo`, `translate`); recreate symlinks for the packs you keep (see step 5) |
| `template/.agents/skills/` | `./.agents/skills/` | Only the packs this project needs (see step 5) |
| `template/agent_docs/` | `./agent_docs/` | Skeleton: empty modules/ |
| `template/scripts/translate.py` | `./scripts/translate.py` | iOS localized apps only |
| `template/scripts/setup-memory-symlink.sh` | `./scripts/setup-memory-symlink.sh` | Projects that keep Claude memory in the repo (`memory/`); run it once per machine by its absolute path |
| `template/.mcp.json` | `./.mcp.json` | Delete server entries that don't apply |

Also create if missing:
- `CHANGELOG.md` with a `## [Unreleased]` heading
- The shared TODO file (at the path from step 1) with a platform section for this project

## 3. Fill tokens

Every `{{TOKEN}}` in the copied files must be replaced. Find them all:

```bash
grep -rln "{{" .claude/ .mcp.json CLAUDE.md agent_docs/ scripts/ 2>/dev/null
```

| Token | Meaning | Fill from |
|---|---|---|
| `{{PROJECT_NAME}}` | Product/app name | user / repo name |
| `{{DEFAULT_BRANCH}}` | Integration branch PRs target (e.g. `development`) | step 1 |
| `{{TODO_PATH}}` | Shared TODO path relative to the repo root (e.g. `../TODO.md` or `TODO.md`) | step 1 |
| `{{TODO_SECTION}}` | This project's `##` section in the TODO (e.g. `iOS`) | step 1 |
| `{{BACKEND_REPO}}` | Companion backend repo path | step 1 (or delete the sections using it) |
| `{{BUILD_CMD}}` / `{{TEST_CMD}}` / `{{LINT_CMD}}` | Exact shell commands, in CLAUDE.md; `{{TEST_CMD}}` also fills `.claude/test-commands` | step 1 detection |
| `{{SRC_DIR}}` / `{{TEST_DIR}}` | Source and test folders the `/release` TODO gate greps (e.g. `Pulse` and `PulseTests`, `src` and `e2e`) | step 1 detection |
| `{{SUPABASE_PROJECT_REF}}` | Supabase project ref in `.mcp.json` | user (or delete the server entry) |

After replacing, `grep -rn "{{" ...` over the same paths must return nothing.

## 4. Resolve [kit:] markers

The template files contain `[kit: ...]` markers wherever content is stack-specific or needs a judgment call. Find them all:

```bash
grep -rn "\[kit:" CLAUDE.md .claude/ agent_docs/ 2>/dev/null
```

For each marker: keep, delete, or rewrite the marked content per its instruction, then REMOVE the marker itself. Key ones:

- **`.claude/settings.json` hook**: the shipped command reads the edited file's path from the hook's JSON stdin (`jq -r '.tool_input.file_path'`, so `jq` must be on PATH; Claude Code sets no `$CLAUDE_FILE_PATHS`), then formats a `.swift` file with swiftformat and lints it with swiftlint `--strict --force-exclude`, exiting 2 on a violation so Claude sees it. For other stacks, swap in the equivalent (e.g. prettier + eslint for web, ruff for Python) and keep the shape: path from stdin, format silently, lint strict with `exit 2`. For a Swift project whose `.swiftlint.yml` has an `excluded:` list, add `allow_zero_lintable_files: true` to it, otherwise an edit to an excluded file fails the hook with "No lintable files found".
- **`open-pr` step 6b audit matrix**: iOS/Axiom auditor table. For non-iOS stacks, replace with equivalent review agents or a single `/code-review` run.
- **CLAUDE.md "Skills to invoke before planning"**: list this stack's pre-plan skills (Axiom routers for iOS, web skills for Next.js); the global `/implement` reads this section.
- **`translate` skill**: iOS String Catalog only. If kept, rewrite the language list, tone rules, and product context; also update the language list inside `scripts/translate.py`.
- **`release` skill**: iOS versioning (pbxproj) and TestFlight checklist. Adapt for other stacks.

After resolving, `grep -rn "\[kit:"` must return nothing.

## 5. Choose skill packs

Workflow skills are user-level (`global/skills/` → `~/.claude/skills/`, see "New machine restore"); nothing to copy per project.

Per-project skills (always copy): `open-pr`, `release`, `show-todo`

Conditional:

| Skill / pack | Copy when |
|---|---|
| `translate` + `scripts/translate.py` | iOS app with String Catalog localization |
| `.agents/skills/supabase-*` (24 pentest/audit skills) | Project uses Supabase |
| `.agents/skills/vercel-*` (3) + `web-design-guidelines` | Web frontend work |
| `.claude/rules/*.md` (Swift lesson files) | Swift projects only |

Pack skills live in `.agents/skills/<name>/` with a relative symlink from `.claude/skills/<name>` (cross-agent convention — Cursor/Codex can read `.agents/`). Recreate symlinks like:

```bash
ln -s ../../.agents/skills/supabase-pentest .claude/skills/supabase-pentest
```

**gstack is not vendored** (41MB browser-automation tooling). If wanted, copy `.agents/skills/gstack/` from an existing project (e.g. `~/Desktop/Repos/Pulse/Pulse-iOS`) and symlink it the same way.

## 6. Verify & commit

- `ls -la .claude/skills/` — every symlink resolves (no broken links)
- `grep -rn "{{" CLAUDE.md .claude/ .mcp.json agent_docs/ scripts/ 2>/dev/null` — empty
- `grep -rn "\[kit:" CLAUDE.md .claude/ agent_docs/ 2>/dev/null` — empty
- Commit everything as `chore: add claude setup from claude-kit`
- Tell the user: setup is done, restart the Claude Code session so the new CLAUDE.md, rules, and skills load

## Keeping the kit fresh

Workflow skills live in `~/.claude/skills`: edit them there and snapshot into `global/skills/` (see "Updating the snapshot"); every project on the machine picks the change up immediately. When a per-project skill, rule, or hook improves in a live project, copy it back here, re-genericize (restore tokens/markers), and push. This repo is the source of truth for NEW projects; live projects do not auto-update from it.

## New machine restore

`global/` is a snapshot of `~/.claude` (machine-level config). To set up a fresh machine:

1. Copy contents: `global/CLAUDE.md`, `global/settings.json` → `~/.claude/`; `global/hooks/` → `~/.claude/hooks/`; `global/skills/` → `~/.claude/skills/`; `global/agents/` → `~/.claude/agents/`
2. Install dependencies the hooks/statusline need: `brew install jq gh` (and `gh auth login`)
3. Marketplaces + plugins (settings.json already carries `enabledPlugins` and `extraKnownMarketplaces`; add the missing marketplace registrations):
   - `claude plugin marketplace add CharlesWiltgen/Axiom` (axiom)
   - `claude plugin marketplace add DietrichGebert/ponytail` (ponytail)
   - `claude plugin marketplace add alirezarezvani/claude-skills` (claude-code-skills)
   - Then in Claude Code: `/plugin install axiom@axiom-marketplace`, `/plugin install ponytail@ponytail`
4. **Touch Bar hooks are optional**: the SessionStart launch hook opens `~/Applications/ClaudeTouchBar.app` (built from `~/Desktop/Repos/ClaudeTouchBar`), and the Notification hook, `statusLine` and `subagentStatusLine` run scripts inside its bundle. On machines without the app, remove those two hook entries and both status lines from `settings.json`, and keep `session-start-scan.sh`.
5. Per-project memory (`~/.claude/projects/*/memory/`) is NOT in this kit. The Pulse repos keep their memory in the repo (`memory/`) and link the harness dir to it with the template's `scripts/setup-memory-symlink.sh`; run that script by its absolute path after cloning. Running it again is safe: it keeps a correct link, replaces a link to another folder, and backs up a real folder under a dated name.
6. No effort alias: `settings.json` persists `high` per model (`modelSettings`), and `--effort` or `CLAUDE_CODE_EFFORT_LEVEL` would override it, the env var even over agent `effort` fields. Leave `~/.zshrc` without one.
7. `second-opinion` runs on Fable, so its first request on a new machine may show the usage-credits consent prompt.

## Updating the snapshot

When `~/.claude` config changes meaningfully (new hook, new global rule), refresh `global/` from the live files and push:

```bash
cp ~/.claude/CLAUDE.md global/
jq 'del(.autoMode)' ~/.claude/settings.json > global/settings.json   # autoMode holds machine-local environment notes
cp ~/.claude/hooks/*.sh global/hooks/
rsync -a --exclude synced ~/.claude/skills/ global/skills/   # synced/ holds the claude.ai account skills
rsync -a --delete ~/.claude/agents/ global/agents/   # --delete drops an agent removed from the live config
```
