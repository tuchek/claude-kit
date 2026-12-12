# SETUP.md: claude-kit install playbook

This file is written for Claude, not humans. You (Claude) are installing this kit into a target project, and this file plus the kit checkout are all you have to go on. Follow the steps in order. The user invokes this by saying something like: "Set up this project from <kit-repo-url>."

An install is the core (`template/`) plus the sheet of each stack the project uses (`stacks/<stack>/STACK.md` and the files beside it). Where a sheet and this file disagree about something stack-specific, the sheet wins.

In the commands below, `$KIT` is the absolute path of the kit checkout. Every command runs from the target project's root unless it says otherwise. Shell variables do not survive between Bash calls, so set `KIT=...` at the top of each call that uses it.

## Layout

- `template/`: the stack-neutral core, copied into every target project. `CLAUDE.template.md` becomes `CLAUDE.md`. `dot-claude/` becomes `.claude/` (`test-commands`, plus `open-pr.md` and `release.md`: the project's part of the user-level `/open-pr` and `/release` skills). Beside them: `.mcp.json`, `agent_docs/` and `scripts/setup-memory-symlink.sh`
- `stacks/<stack>/`: one folder per stack (`ios`, `web`, `backend`, `android`). `STACK.md` is the sheet. Beside it sits `dot-claude/settings.json` (the stack's format-and-lint hook) and, where the stack has them, `dot-claude/rules/`, `dot-claude/agents/`, `dot-claude/skills/` and `scripts/`
- `packs/`: vendored skill packs, `supabase-pentest/` (23 skills) and `vercel-web/` (4 skills). Step 6 installs them
- `global/`: NOT copied per project; it is a snapshot of `~/.claude` for setting up a new machine (see "New machine restore" at the bottom). The machine's `CLAUDE.md` is stored there as `global/CLAUDE.global.md`: under its live name it would load as project instructions in every session that reads a file under `global/`. `tools/restore.sh` installs it as `CLAUDE.md` and `tools/snapshot.sh` writes it back under the kit's name
- `global/skills/`: the eleven user-level workflow skills (`implement`, `autopilot`, `merge-it`, `post-merge`, `push`, `next`, `fix-audits`, `add-todo`, `open-pr`, `release`, `show-todo`). Installed once per machine into `~/.claude/skills/`, never copied per project; each reads the integration branch, TODO path/section, commands and pre-plan skills from the project's CLAUDE.md, and `open-pr` and `release` also read the project's `.claude/open-pr.md` and `.claude/release.md`
- `global/agents/`: user-level subagents (five), installed into `~/.claude/agents/`. `implementer` (Sonnet 5.5) writes the code after `/implement`'s plan approval, at the effort the planning model names on the plan's implementer line (medium, high, xhigh or max), which `/implement` passes as the Agent tool's `effort` at launch. It consults the advisor only when stuck on the same error twice; `Explore`, `tests` and `docs` never do. `Explore` (replaces the built-in), `tests` and `docs` run on Haiku; `second-opinion` reviews complex plans on Fable. `tests` needs `~/.claude/hooks/tests-guard.sh` (in `global/hooks/`), which limits its Bash to the repo's `.claude/test-commands`
- `tools/check.sh` checks the kit's own contract (see "Keeping the kit fresh"); `tools/check-project.sh` checks an installed project against it (step 7); `tools/snapshot.sh` and `tools/restore.sh` move the machine config between `~/.claude` and `global/` (see "New machine restore" and "Updating the snapshot"); `tools/cold-install.sh` runs this file headless in a scratch repo and checks the result; `tools/usage.py` measures token use (see README.md)

Why `dot-claude/` and `CLAUDE.template.md`: Claude Code loads a subdirectory's `CLAUDE.md`, `.claude/rules/` and `.claude/skills/` as soon as a session reads a file there. Stored under live names, the kit's payload would act as the kit's own rules and skills, so it is stored under inert names and you map them at copy time. `global/CLAUDE.global.md` is the same case: the two machine scripts do its mapping. The root `CLAUDE.md` is the one live file, and it is the kit's own, not a template.

## How the core and a sheet fit together

Three kinds of marker appear in the core files. After the install none may remain.

- `[kit: slot <id>]`, alone on its line: a slot. The sheet supplies its content (step 3d).
- `[kit: <instruction>]`: a judgment call. You resolve it from what you know about the project (step 5). It can sit alone on a line, after a heading, or inside a sentence.
- `{{TOKEN}}`: a value to fill in (step 4).

A sheet, `stacks/<stack>/STACK.md`, has these sections, in this order:

| Section | Holds |
|---|---|
| `# Stack: <name>` | one paragraph on what the sheet covers, then its provenance line |
| `## Detect` | the signals that confirm the stack, and the flavors it distinguishes if it has any |
| `## Commands` | how to detect `{{BUILD_CMD}}`, `{{TEST_CMD}}` and `{{LINT_CMD}}`, and the defaults for a repo with no code yet |
| `## Tokens` | the tokens this sheet uses beyond the table in step 4 |
| `## Files` | a table: source (inside the stack folder), destination (in the project), when to copy |
| `## Test commands` | the lines for `.claude/test-commands` |
| `## MCP` | which entries of `.mcp.json` to keep, and which to add |
| `## After setup` | tool installs and configuration the hook depends on |
| `## Slots` | one `### <slot id>` section per slot in the table below |

A sheet may add sections of its own (the backend sheet's `## Client repos`). Read the whole sheet and follow them where their heading's condition holds.

A slot's **body** is everything under its `### <id>` heading, up to the next `## ` or `### ` heading, without the blank lines at its start and end. It replaces the marker line verbatim. A body that is the single word `none` means: delete the marker line and put nothing in its place. If that leaves a section with only its heading (in Docs, only its heading and table header), delete the section with its heading. The user-level skill skips a step that has no section, and the other steps keep their numbers. The one exception is `claude.pre-plan`: if it is `none`, write "None apply; verify APIs with the `docs` agent." under its heading, so the section is never empty. Where a body holds alternatives under bold label lines, a flavor (`**react-next**:`) or a condition (`**With the plugin**`), keep the text under the label that fits this project, and drop the other labeled text and the label lines themselves. A sheet that uses labels says how they work at the top of its `## Slots`.

The 14 slots:

| Slot | Lands in | The body is |
|---|---|---|
| `claude.pre-plan` | `CLAUDE.md`, "Skills to invoke before planning" | an intro sentence, the table of skills, and how those skills are installed (step 6) |
| `claude.conventions` | `CLAUDE.md`, Conventions | top-level bullets; the core's `[kit: add what else...]` line after the marker continues the list |
| `claude.quality` | `CLAUDE.md`, Code Quality Tools | top-level bullets; the core's CI bullet after the marker continues the list |
| `open-pr.preflight` | `.claude/open-pr.md`, Preflight (step 1) | top-level bullets that continue step 1's list, after the Backend check bullet the core holds |
| `open-pr.lint` | `.claude/open-pr.md`, Lint (step 2) | changed-file lint, and the formatter check that catches a dead hook |
| `open-pr.build` | `.claude/open-pr.md`, Build (step 3) | the build command and what a failure means |
| `open-pr.test` | `.claude/open-pr.md`, Test (step 4) | the test command, or the evidence to gather where no suite exists |
| `open-pr.localization` | `.claude/open-pr.md`, Localization (step 5) | the localization check. `none` drops the section; the numbering of the other steps stays |
| `open-pr.reviews` | `.claude/open-pr.md`, Reviews (step 6b) | which auditors or reviews run for which files, what the diff-size gate skips, extras for 6c |
| `open-pr.docs` | `.claude/open-pr.md`, Docs (step 8), under the table header | table rows |
| `open-pr.verification` | `.claude/open-pr.md`, Verification (step 9) | top-level bullets, one per check, which `/open-pr` writes as sub-bullets of the PR body's Verification bullet |
| `release.version` | `.claude/release.md`, Version (step 1) | top-level text: where the version lives and how it is raised |
| `release.audit` | `.claude/release.md`, Audit (step 4) | the full audit suite |
| `release.distribution` | `.claude/release.md`, Distribution (step 8) | the distribution checklist |

A slot body may itself hold `{{TOKEN}}`s and `[kit: ...]` judgment markers; resolve them in steps 4 and 5 like any others.

## 0. Preconditions

- The target project repo exists and is git-initialized; you are in its root.
- The kit is cloned somewhere readable (scratchpad is fine). Set `KIT` to its absolute path.
- `jq` is on PATH. The hooks read the edited file's path with it, and a hook without `jq` silently does nothing.
- This machine has the global config: `ls ~/.claude/hooks/tests-guard.sh ~/.claude/skills/implement ~/.claude/skills/open-pr`, or the same paths under `$CLAUDE_CONFIG_DIR` if that is set. If they are missing, tell the user to run "New machine restore" (below) first; the project's `.claude/open-pr.md` and `.claude/release.md` are read by the user-level `/open-pr` and `/release` skills, and `.claude/test-commands` by the `tests` agent and its hook.

## 1. Inspect the target project

Detect as much as possible before asking anything.

**Stack.** Run:

```bash
find . -maxdepth 2 \( -name .git -o -name node_modules \) -prune -o \( -name '*.xcodeproj' -o -name '*.xcworkspace' -o -name Package.swift -o -name package.json -o -name index.html -o -name 'settings.gradle*' -o -name AndroidManifest.xml \) -print
ls -d supabase/config.toml supabase/config.jsonc supabase/config.json supabase/migrations supabase/functions 2>/dev/null || true
```

| Sheet | Signals |
|---|---|
| `ios` | `*.xcodeproj`, `*.xcworkspace` or `Package.swift` |
| `web` | `package.json`, or `index.html` with no `package.json` |
| `backend` | `supabase/config.toml` (or `config.jsonc`, `config.json`), `supabase/migrations/` or `supabase/functions/` |
| `android` | `settings.gradle`, `settings.gradle.kts` or `AndroidManifest.xml` |

- **One sheet matches**: use it.
- **An app sheet (`ios`, `web` or `android`) and `backend` both match**: the repo holds its own `supabase/` folder next to the app. Use both, the app sheet first. If the repo has a `package.json` and `supabase/` but no front end (the web sheet's Detect says what counts as one), it is the backend alone.
- **The app's Supabase project lives in a sibling repo** (the user names a companion backend repo, and this repo has no `supabase/` folder): use the app sheet alone, plus the `## Client repos` section of `stacks/backend/STACK.md`. That section gives the two Supabase rows for the pre-plan table and the paths to name in the backend check. Do not apply the backend sheet's files, hook or slots.
- **Two app sheets match**: a `package.json` beside an Xcode project or a Gradle build is usually tooling, and the app stack wins. If that does not settle it, ask the user which stack this repo ships.
- **Nothing matches and the repo has no source yet**: ask the user which stack the project will be (`ios`, `web`, `backend`, `android` or another), then use that sheet's defaults for the commands. The install writes the Claude setup only: it never creates project code (no Xcode or Gradle project, no `npm init`).
- **Nothing matches and the repo has code in another stack** (Python, Go, and so on), or the user names a stack with no sheet: use no sheet. See "No sheet" in step 3.

Then read every chosen sheet in full (in the sibling-repo case, only that one section of the backend sheet). Its `## Detect` confirms the stack and picks the flavor where it has flavors, and its `## Commands` says how to detect the build, test and lint commands.

**Other facts to detect:**

- **Build / test / lint commands**: as the sheet's `## Commands` says, checked against the project's manifest, scripts or CI config. They go into `{{BUILD_CMD}}`, `{{TEST_CMD}}` and `{{LINT_CMD}}`. Running one to check it may leave build output behind (`.build/`, `.next/`): delete it afterwards unless `.gitignore` covers it.
- **Default/integration branch**: `git branch -a`. Is there a `development` branch, or is `main` the only one? The workflows assume feature branches merge to an integration branch that periodically promotes to `main`. When `development` exists, it is the integration branch and `{{DEFAULT_BRANCH}}` is `development`: there is nothing to ask. If only `main` exists, ask whether to create `development`. If the answer is no, `{{DEFAULT_BRANCH}}` is `main` and the project gets no `.claude/release.md` (step 3a). The install is committed on the integration branch, so check it out before you write anything: `git checkout development`, or `git checkout -b development` when the user asked for a new one.
- **Workspace shape**: single repo, or a multi-repo workspace with siblings (backend, web, android)?
- **Memory in the repo**: is there a `memory/` folder at the root? It decides whether step 2 copies the memory-symlink script.

Ask the user ONLY what you cannot detect, in one message:

- Where the shared TODO lives (repo-root `TODO.md`, or a parent-folder `../TODO.md` shared across sibling repos)
- Whether to create `development`, if only `main` exists
- Supabase project ref, if the project uses Supabase
- Companion backend repo path, if any
- What a chosen sheet's `## Detect` or `## Commands` says to ask (the backend sheet: the folder of the shared API contract types and the client repos; the web sheet: the host and the production URL)

A fact the user does not know yet is never invented: step 5 says how to write it down as open.

## 2. Copy the core

First see what the project already has: `ls -d CLAUDE.md .claude .mcp.json agent_docs scripts 2>/dev/null`. Never overwrite a file the project owns. The rules for the ones that exist:

- `CLAUDE.md`: run `mv CLAUDE.md CLAUDE.md.orig` first. You fold the old file into the new one at the end of step 5.
- `.mcp.json`: keep the project's file and add the entries step 3c names instead of copying the kit's.
- `.claude/test-commands`: keep the project's lines; step 3c appends the sheet's.
- `.claude/skills/open-pr/`, `.claude/skills/release/` or `.claude/skills/show-todo/`: the project came from an older kit. Do not install on top of it. Follow "Moving an existing project to the user-level pipeline" (near the end of this file) instead.
- Any other file: keep the project's version and say so in your final report.

Copy (`cp -n` never overwrites; it may exit 1 for a file it skipped, which is fine):

```bash
mkdir -p .claude agent_docs
cp -n "$KIT/template/CLAUDE.template.md" CLAUDE.md
cp -n "$KIT/template/dot-claude/test-commands" .claude/test-commands
cp -n "$KIT/template/dot-claude/open-pr.md" .claude/open-pr.md
cp -n "$KIT/template/dot-claude/release.md" .claude/release.md
cp -Rn "$KIT/template/agent_docs/." agent_docs/
[ -e .mcp.json ] || cp "$KIT/template/.mcp.json" .mcp.json
```

If the repo has a `memory/` folder (step 1), also `mkdir -p scripts && cp -n "$KIT/template/scripts/setup-memory-symlink.sh" scripts/`. The script links `memory/` into Claude's auto-memory location; the user runs it once per machine by its absolute path.

Also create if missing:

- `CHANGELOG.md`: a `# Changelog` title and an empty `## [Unreleased]` section
- The shared TODO file (at the path from step 1), or this project's section in it when the file exists: a `# <Project> TODO` title, then `## <section>` (the `{{TODO_SECTION}}` value) with the headings `### P0`, `### P1`, `### P2` and `### P3` under it. `/add-todo` files each item under a `####` subsection of one of those. If the file is outside the repo, there is nothing to commit for it.

## 3. Apply the sheet

With two sheets, do every part of this step for the app sheet first, then for the backend sheet. With no sheet, read "No sheet" at the end of this step instead.

### 3a. Files

Copy each row of the sheet's `## Files` table whose "When" holds for this project. The Source is relative to the sheet's folder (`stacks/<stack>/`); the Destination is relative to the project root and already uses `.claude/` where the source says `dot-claude/`. Copy a folder as `cp -Rn "$KIT/stacks/<stack>/dot-claude/rules/." .claude/rules/` after a `mkdir -p`. The one file never copied plain is `settings.json` (step 3b).

A sheet can say to skip a core file: `.claude/release.md` (for a repo whose PRs target the default branch) or `.claude/test-commands` (for a stack with no test suite). The skip condition is a fact about the project, so check it against the project. When it holds, delete the file step 2 copied. For `.claude/release.md`, also delete the "Release Workflow" section of `CLAUDE.md`, and cut `/release` and `.claude/release.md` out of the Shipping bullet under "How to work", so that it names `/open-pr` and `.claude/open-pr.md` only. For `test-commands`, also delete the sentence about the `tests` agent in the "How to test" section of `CLAUDE.md`, and follow the sheet's `## Commands` for what that section holds. With two sheets, skip a file only when no sheet needs it. Skip `.claude/release.md` also when `{{DEFAULT_BRANCH}}` is `main`.

### 3b. The hook

Merge the sheet's `dot-claude/settings.json` into the project's `.claude/settings.json`. If the sheet's Files table gives no hook for this project (its "When" does not hold), skip this part. This one command does it for a project with no settings file, for one that has other settings, and for the second sheet of a two-sheet install; run it once per sheet, with `<stack>` replaced by the sheet's folder name:

```bash
[ -f .claude/settings.json ] || echo '{}' > .claude/settings.json
jq --slurpfile s "$KIT/stacks/<stack>/dot-claude/settings.json" '
  .hooks.PostToolUse //= [] |
  if any(.hooks.PostToolUse[]; .matcher == "Edit|Write")
  then .hooks.PostToolUse |= map(if .matcher == "Edit|Write" then .hooks += $s[0].hooks.PostToolUse[0].hooks else . end)
  else .hooks.PostToolUse += $s[0].hooks.PostToolUse end' \
  .claude/settings.json > .claude/settings.json.new && mv .claude/settings.json.new .claude/settings.json
```

The result keeps one `Edit|Write` matcher whose `hooks` array holds both stacks' commands. Each command reads the edited file's path from the hook's JSON on stdin (`jq -r '.tool_input.file_path'`; Claude Code sets no `$CLAUDE_FILE_PATHS`), does nothing for a file outside the project or of another type, formats the file, lints it, and exits 2 on a violation so Claude sees the output. It may hold `{{TOKEN}}`s; step 4 fills them.

### 3c. Test commands and MCP

- **`.claude/test-commands`**: replace its last line, the `[kit: ...]` marker, with the sheet's `## Test commands` lines, one command per line. Each runs exactly as written. A sheet's line may hold a fill-in (`[kit: scheme]`) or a `{{TOKEN}}`: fill them here, with the values from step 1. For each runner that takes a test filter, a line with a single `<filter>` placeholder is allowed; it takes one test name, suite or path and nothing else. With two sheets, the app's lines come first. In a project that already had the file (step 2), append the sheet's lines instead and leave its other lines alone. If the file is being skipped (3a), do nothing.
- **`.mcp.json`**: follow the sheet's `## MCP`. With no instruction, keep `supabase` only if the project uses Supabase, in its own `supabase/` folder or through a companion backend repo (`{{SUPABASE_PROJECT_REF}}` is then filled in step 4); otherwise delete the entry. The core carries no GitHub server: the workflows reach GitHub through the `gh` CLI. Add the entries the sheet gives. If no server is left, delete `.mcp.json`. In a project that already had a `.mcp.json`, add the entries to its `mcpServers` and touch nothing else.

### 3d. Slots

For each slot marker in the copied files, in the order they appear:

```bash
/usr/bin/grep -rn --exclude-dir=worktrees -F '[kit: slot ' CLAUDE.md .claude
```

find the slot's `### <id>` section in the sheet, take its body, and replace the marker line with it, as "How the core and a sheet fit together" describes. With two sheets, put the app sheet's body first and the backend's right after it; `none` plus a body is just the body, and two `none`s delete the marker. Use the Edit tool, not sed: bodies hold backticks, pipes and quotes. You may fill a body's tokens and resolve its markers as you paste it.

A project without `.claude/release.md` (3a) has no `release.*` markers: those three slots, the markers inside their bodies, and `{{SRC_DIR}}` and `{{TEST_DIR}}` are not used.

### 3e. After setup

Do the items in the sheet's `## After setup`: the tools the hook needs, and configuration the hook depends on. Install what you can (a package manager, the project's own `npm ci`) and note what you installed. Whatever needs the user (a `/plugin ...` line only they can type in a Claude Code session, a system install you should not run unasked) goes into your final report. A hook whose tool is missing exits 0 quietly and protects nothing, so check that the tools are really on PATH (`command -v <tool>`). When an item tells you to add lines to a file the project owns (an ignore file, `.editorconfig`, a lint config), add those lines, leave the rest of the file alone, and name the file in your final report.

### No sheet

For a stack with no sheet, the core still works through judgment:

- Copy the core as in step 2, and skip 3a, 3b and 3d as written.
- Resolve every slot marker yourself, in the shape of the nearest sheet: read that sheet's slot bodies as the pattern and write each body for this project. Use only commands you have run in this project and seen succeed. `none` is a valid answer for a slot that does not apply.
- Hook: write one in the shape of the other sheets' (path from stdin, stop for files outside the project or of another type, format quietly, lint strict, exit 2 on a violation, exit 0 quietly when the tool is missing), or leave the hook out. Do not invent a linter command you have not run.
- `.claude/test-commands`: the project's real test command, plus one `<filter>` variant for each runner that takes a filter.
- "Skills to invoke before planning": if the project has no skills for the stack, write the one line "None apply; verify APIs with the `docs` agent."

## 4. Fill tokens

Every `{{TOKEN}}` in the copied files must be replaced. Find them all (judge by the output, not the exit status; the command prints nothing once all are filled):

```bash
/usr/bin/grep -rnE --exclude-dir=worktrees '\{\{[A-Z][A-Z0-9_]*\}\}' CLAUDE.md .claude .mcp.json agent_docs scripts/setup-memory-symlink.sh scripts/translate.py 2>/dev/null
```

The pattern matches kit tokens only (two braces around an upper-case name), so the JSX `style={{...}}` in a copied auditor is not a hit, and the list names only what the setup wrote. Use `/usr/bin/grep`, not `grep`: the shell's `grep` may be a function that skips files the repo's `.gitignore` covers, and some repos keep `.claude/` and `CLAUDE.md` ignored.

| Token | Meaning | Fill from |
|---|---|---|
| `{{PROJECT_NAME}}` | Product/app name | user / repo name |
| `{{DEFAULT_BRANCH}}` | Integration branch PRs target (e.g. `development`) | step 1 |
| `{{TODO_PATH}}` | Shared TODO path relative to the repo root (e.g. `../TODO.md` or `TODO.md`) | step 1 |
| `{{TODO_SECTION}}` | This project's `##` section in the TODO (e.g. `iOS`) | step 1 |
| `{{BACKEND_REPO}}` | Companion backend repo path | step 1 (or delete the sections using it) |
| `{{BUILD_CMD}}` / `{{TEST_CMD}}` / `{{LINT_CMD}}` | Exact shell commands, in CLAUDE.md | the sheet's `## Commands`, checked against the project (step 1) |
| `{{SRC_DIR}}` / `{{TEST_DIR}}` | Source and test folders the TODO gate in `.claude/release.md` greps (e.g. `MyApp` and `MyAppTests`, `src` and `e2e`); unused where the sheet gives the gate's whole command | step 1 detection |
| `{{SUPABASE_PROJECT_REF}}` | Supabase project ref in `.mcp.json` | user (or delete the server entry) |

Stack tokens are listed in the `## Tokens` section of the sheet that uses them, with the value to fill; this table does not repeat them. A sheet whose Tokens section says "None beyond SETUP's table" adds none. A token can sit inside a slot body you pasted, in the hook in `.claude/settings.json`, or in `.claude/test-commands`.

How to fill:

- Replace each token with the Edit tool, `replace_all`, one token at a time. Do not use `sed`: a value holding `|`, `&`, `\` or the delimiter breaks it, and macOS and Linux disagree on `-i`.
- In `.claude/settings.json` the value lands inside a JSON string. Escape `\` and `"` the way JSON does. The checker in step 7 parses the file with `jq empty`.
- When the project has no test folder, delete ` {{TEST_DIR}}/` from the TODO-gate command in `.claude/release.md` instead of naming a folder that does not exist (`grep` exits with an error on a missing path).
- A sheet may give the TODO gate's whole command (the web sheet does for a static site). The code block's line in `.claude/release.md` is then replaced with that command, and `{{SRC_DIR}}` and `{{TEST_DIR}}` are not used.
- `{{BACKEND_REPO}}` with no companion repo: delete the sections using it, which are the "Backend" section of `CLAUDE.md` and the "Backend check" bullet in the Preflight section of `.claude/open-pr.md`. Step 5's markers say so too.
- A value may hold another token (the iOS `{{LINT_CMD}}` holds `{{DEFAULT_BRANCH}}`): fill the commands first, the names and paths after them, and run the grep again.

After replacing, the grep above must print nothing.

## 5. Resolve [kit:] markers

Find them:

```bash
/usr/bin/grep -rn --exclude-dir=worktrees -F '[kit:' CLAUDE.md .claude .mcp.json agent_docs scripts/setup-memory-symlink.sh scripts/translate.py 2>/dev/null
```

For each marker: do what its text says, then REMOVE the marker text itself. A marker runs from `[kit:` to its closing `]`. It tells you to keep, delete or rewrite the content it marks; when it says to delete a section, step or bullet, delete the whole thing, heading included. A marker may sit in a slot body you pasted. A deletion that leaves a section of `.claude/open-pr.md` or `.claude/release.md` with only its heading (the Backend check bullet is the usual case, with an empty Preflight slot) deletes that section too, the same rule as for a `none` slot. Three rules hold for all of them:

- **Nothing to change is a valid answer.** When the content a marker points at already fits the project (an auditor's scan paths, the tools a rule file assumes), just remove the marker.
- **Never invent a fact.** When a marker needs something neither the repo nor the user can tell you yet (a production URL, a host, a build setting in a project with no code), write the sentence so it says the fact is not decided and what to fill in later, and list it in your final report.
- **Delete rather than rewrite** in the rule, auditor and skill files a sheet ships: drop the lines and sections that do not match the project, and do not replace them with rules of your own.

A deletion can take a line break with it: an Edit with an empty replacement may join the line to the next one. After deleting a marker or a sentence, look at the lines around it. Every heading keeps the blank line above it, and each command in a code block stays on its own line.

The core's own markers, with where the answer comes from:

- **CLAUDE.md "What"**: one paragraph from the README, the manifest and what you learned in step 1.
- **CLAUDE.md "Backend"**, and the **"Backend check"** bullet in the Preflight section of `.claude/open-pr.md`: delete unless there is a companion backend repo (a backend repo has none: its clients are not its backend). If there is one, name the paths in this repo whose change means a schema change.
- **CLAUDE.md "Design constraints"**: the project's non-negotiables, from its README or docs. Never invent product rules: when the repo states none, delete the section.
- **"Check sibling repos..."** in "How to work": keep only in a multi-repo workspace.
- **CLAUDE.md "Conventions", the add-what-else marker**: what a fresh session must know that the slot's bullets lack (naming, build settings, file headers); delete the line when there is nothing.
- **CLAUDE.md "CI"**: what CI runs and on which branches, read from the CI config; "none" when there is no CI.
- **CLAUDE.md "Release Workflow"**: deleted with `.claude/release.md` (3a).
- **`.claude/open-pr.md`, the marker that ends the opening paragraph**: one sentence on what this project's steps add or drop, such as an argument a step takes or a step with no section here; delete the marker when there is nothing to say.
- **`.claude/open-pr.md`, Docs (step 8)**: point the table's paths at the project's real docs (README, docs folder, API docs), and drop a row whose trigger cannot occur here or whose file the project lacks. The two rows every project shares (commands changed, a lesson worth keeping) are in the skill, not here.
- **Files a sheet ships** (rules, auditors, the iOS `translate` skill): their own markers say what to rewrite, under the three rules above.
- **`.claude/test-commands`**: already handled in step 3c.

If you set `CLAUDE.md` aside as `CLAUDE.md.orig` in step 2, fold it in now: its project-specific content (what the product is, constraints, conventions, lessons) replaces the kit placeholders it overlaps with, and any section of the original the skeleton lacks is kept as it is. Then delete `CLAUDE.md.orig`.

After resolving, the grep above must print nothing.

## 6. Skill packs

Workflow skills are user-level (`global/skills/` to `~/.claude/skills/`, see "New machine restore"); nothing to copy per project. That includes `/open-pr`, `/release` and `/show-todo`: the project's part of the first two is `.claude/open-pr.md` and `.claude/release.md`, which came with the core in step 2.

The packs are the vendored skill sets in `packs/`. The sheet's `claude.pre-plan` slot says which of them the stack uses and how its skills are installed; carry that out. The packs:

| Pack | Install when |
|---|---|
| `packs/supabase-pentest/` (23 audit skills) | only when the user has asked for the audit skills. Do not ask: for a project that uses Supabase, name the pack in your final report. `/open-pr` never runs them |
| `packs/vercel-web/` (4 skills) | web frontend work, if the sheet's pre-plan lists them |

A pack skill is installed as `.agents/skills/<name>/` (the cross-agent convention, so Cursor and Codex can read it too) with a relative symlink `.claude/skills/<name>` pointing to `../../.agents/skills/<name>`. For a whole pack:

```bash
PACK=vercel-web   # or supabase-pentest
mkdir -p .agents/skills .claude/skills
for d in "$KIT/packs/$PACK"/*/; do
  [ -d "$d" ] || continue
  n=$(basename "$d")
  mkdir -p ".agents/skills/$n"
  cp -R "$d." ".agents/skills/$n/"
  ln -sfn "../../.agents/skills/$n" ".claude/skills/$n"
done
```

For a single skill, run the loop body with its name. Re-running is safe. Afterwards `ls -l .claude/skills` should show one link per skill; if it shows none, `KIT` was wrong.

Supabase's own two skills (`supabase` and `supabase-postgres-best-practices`) are not vendored. When the project uses Supabase, install them from their source, from the project root:

```bash
npx skills add supabase/agent-skills -s '*' -a claude-code -y
```

It writes them into `.claude/skills/` and records them in `skills-lock.json`. They are installed per machine, not committed: the backend sheet gives the lines that keep the copies out of git (in its `claude.pre-plan` body, and in `## Client repos` for a client repo).

gstack (browser-automation tooling, 41 MB) is not vendored. If the user wants it, copy `.agents/skills/gstack/` from a live project that has it and symlink it the same way.

Plugin installs the pre-plan slot names (Axiom for iOS, Google's Android skills, and the like) are `/plugin ...` lines that only the user can type in a Claude Code session. List them in your final report. A line that is a `claude plugin ...` shell command you may run yourself.

## 7. Verify and commit

Run each check; every one must come out as stated.

1. Run the project checker from the project root. It reads the project and writes nothing, and it must end with `project checks passed`:

   ```bash
   "$KIT/tools/check-project.sh"
   ```

   It checks the contract every installed project meets: `CLAUDE.md` names an integration branch that exists ("PRs target"), no `{{TOKEN}}`, `[kit:` marker or stray `none` is left, the JSON files parse and no symlink under `.claude/skills` is broken, `.claude/open-pr.md` and `.claude/release.md` hold only sections the user-level skills run, no project skill shadows a user-level one, no hook matcher names the removed MultiEdit tool, and each rule's frontmatter holds `paths` and nothing else. Each `FAIL:` line is a defect to fix, then run it again. A `WARN:` line needs a look, not a fix: a rule whose `paths` pattern matches no file yet can be right in a project with no such code.

2. The hook works (skip this when step 3b installed no hook). First confirm the tools it calls are installed (`command -v <tool>`, from the sheet's After setup), because a hook whose tool is missing exits 0 and the test would pass for the wrong reason. If a tool is missing and you may not install it, skip this check and say in your report that the hook is untested. Then pipe a payload into the hook from the project root, with a source file the hook acts on (read its `case` patterns; a hook given a file it ignores exits 0 whatever it does). In a repo with no source file yet, write a small scratch file of the right type (the sheet's After setup gives one where it has a smoke test) and delete it afterwards:

   ```bash
   printf '{"tool_input":{"file_path":"%s"}}' "$PWD/<a source file the hook acts on>" | CLAUDE_PROJECT_DIR="$PWD" sh -c "$(jq -r '.hooks.PostToolUse[0].hooks[0].command' .claude/settings.json)"; echo $?
   ```

   It prints `0` for a clean file and `2`, with the violations on stderr, for one that breaks a lint rule. For the second hook of a two-sheet install use `hooks[1]` and a file of that stack. If the project had a `settings.json` before, `PostToolUse[0]` may not be the kit's matcher: look at `jq '.hooks.PostToolUse' .claude/settings.json`. The formatter rewrites the file in place; if `git diff` shows the test file changed and you do not want that reformatting in your commit, `git checkout -- <file>`. To see a `2`, copy a source file to a new name in the same folder, break it, run the command on the copy, then delete the copy.

3. Read `CLAUDE.md` and `.claude/open-pr.md` once, top to bottom, and `.claude/release.md` too when it exists. Every section sits under the heading of a step the project uses, in the Contract's order (Preflight, Lint, Build, Test, Localization, Reviews, Docs, Verification; Version, TODO gate, Audit, Distribution), and a step the project has no section for was dropped on purpose (the opening paragraph may say so). No section is empty, no Docs table has a header and no rows, and nothing needs a backend, a localization check or a release flow the project lacks. Look for the damage a deletion leaves: two lines joined into one, a heading with no blank line above it, two commands on one line of a code block (read the TODO gate in `.claude/release.md` for that).

Commit what the install wrote as `chore: add claude setup from claude-kit`, on the integration branch you checked out in step 1. Do not push: that is the user's call. Stage it by path (`git status --short` shows what the setup added) and leave the project's unrelated changes out. If the project's `.gitignore` covers `.claude/` or `CLAUDE.md`, the project keeps them local on purpose: `git add` will skip them, so do not force-add; say so in your report.

Then tell the user:

- Setup is done and committed on the integration branch, not pushed. Restart the Claude Code session so the new CLAUDE.md, rules, skills and hook load.
- What they must do: the tools you could not install, the `/plugin ...` lines, the environment variable the `supabase` entry in `.mcp.json` reads (`SUPABASE_ACCESS_TOKEN`), running the memory-symlink script if you copied it.
- Which of the project's own files you kept instead of the kit's.
- Where you made a judgment call a person should look at (the "Design constraints" section, the CI line, a slot you wrote yourself in the no-sheet case).

## Keeping the kit fresh

Workflow skills live in `~/.claude/skills`, `/open-pr`, `/release` and `/show-todo` among them: edit them there and snapshot into `global/skills/` (see "Updating the snapshot"); every project on the machine picks the change up immediately.

When a project's rule, hook, own skill, `.claude/open-pr.md` or `.claude/release.md` improves in a live project, copy it back here and re-genericize it (restore tokens and markers), then put each piece where it belongs:

- Wording every stack shares goes into `template/CLAUDE.template.md`, `template/dot-claude/open-pr.md` or `template/dot-claude/release.md`. The steps every project runs and their order are the user-level `/open-pr` and `/release` skills in `global/skills/`, not a project file.
- Wording that belongs to one stack goes into that stack's `### <slot id>` section in `stacks/<stack>/STACK.md`.
- A lesson goes into `stacks/<stack>/dot-claude/rules/` as a short, pattern-shaped entry.
- A hook change goes into `stacks/<stack>/dot-claude/settings.json`. Hooks stay one command per stack.
- Project values become tokens or `[kit: ...]` markers. Leave out project refs, ids, URLs, people's names, PR numbers and dated incident notes; keep the lesson and its reason.
- A new slot needs its marker alone on a line in `template/` and a `###` section, with a body, in every sheet. A new core token goes into the table in step 4; a new stack token goes into that sheet's `## Tokens`. A new stack is a folder shaped like the others, plus a sample file for it in `sample_for()` in `tools/check.sh`.

Then run `tools/check.sh` (needs `jq` and `git`, and `rsync` for the round-trip check); it prints `all checks passed` or one `FAIL:` line per problem. It checks:

- the payload carries no live names (`.claude`, `CLAUDE.md`) and no symlinks under `template/`, `stacks/` and `packs/`, and nothing under `global/` is named `CLAUDE.md` or `.claude` (the machine's file is `global/CLAUDE.global.md`);
- every slot marker in `template/` stands alone on its line, is marked once, and has a non-empty `### <id>` section in every sheet, and a sheet has no slot section the core lacks;
- every sheet has all eight standard sections;
- every `{{TOKEN}}` in `template/` is listed in step 4's table, and every one in a stack folder is listed there or in that sheet's `## Tokens`;
- every JSON file parses;
- each stack's hook is one command that parses under `sh` and, run against stub tools, exits 0 for a file outside the project, for a file of another type, for a clean file and when its tools are missing, and 2 when the linter fails;
- every file in a stack folder is named in its sheet;
- shell and Python scripts parse;
- every top-level frontmatter key of a `SKILL.md`, an agent and a rule file under `template/`, `stacks/` and `global/` is one Claude Code reads (a skill or an agent takes the keys in `tools/check.sh`; a rule takes `paths`), because it ignores any other key without a word;
- no hook matcher names `MultiEdit`, and `global/settings.json` holds no `subagentStatusLine` and no `autoMode`;
- `tools/restore.sh` into an empty config folder, then `tools/snapshot.sh --check` against it, finds no drift;
- every `## <name> (step N)` heading of `template/dot-claude/open-pr.md` and `release.md` is named by the user-level skill that reads it, because a heading renamed on one side only makes the skill skip that step.
- `tools/check-project.sh`, the checker an installed project runs in step 7, fails on the unfilled template copied into a temp repo, passes on a minimal filled project, still passes when that project keeps its own release skill (with no `.claude/release.md`, the user-level skill follows it), and fails once the project holds a copy of a user-level skill (`.claude/skills/implement/`).

Run it before every commit; see the root `CLAUDE.md` for how changes to the kit ship. This repo is the source of truth for NEW projects; live projects do not auto-update from it.

## Moving an existing project to the user-level pipeline

A project installed before the user-level pipeline carries its own `.claude/skills/open-pr/`, `.claude/skills/release/` (when it releases) and `.claude/skills/show-todo/`, and an older setup may carry copies of other user-level skills too. They keep working: with no `.claude/open-pr.md` or `.claude/release.md`, the user-level `/open-pr` and `/release` read the project's own skill file and follow it. The move puts the project's part of them into `.claude/open-pr.md` and `.claude/release.md` and deletes the copies. Older skills have 5 to 8 steps under other names and numbers, so much of this section is judgment. It is written for a session with nobody to ask: where it leaves a choice, take the reading that changes the least behavior and list it under `## Guesses` in your report.

**Start.** Restore the machine first (step 0), set `KIT`, and work from the project's root. The tree must be clean (`git status --short` prints nothing) and the checkout must be on the integration branch: the "PRs target" line of `CLAUDE.md`, or, when it has none, the base branch that the old `open-pr` skill names. If either is wrong, stop and report what you found: you stash, switch and reset nothing. Read the old `open-pr` skill, and the `release` skill when there is one, in full.

**Not every project moves.** A project that ships its own way keeps `.claude/skills/open-pr/SKILL.md`, and the user-level skill follows it. That is the case when the old skill never pushes, opens its merge request on another forge than GitHub, or runs its gates in an order that the project itself states as a rule. Other step numbers, or audits launched at another point, are not such a case. For such a project, change nothing: say so in your report, name the sign you saw, and stop here.

**`/release` can stay behind alone.** The user-level `/release` opens a pull request to `main` and tags the merge. The user-level skill also commits the release on the integration branch and opens that pull request from it, so it needs an integration branch other than `main`. A project whose release does not fit (it promotes the integration branch by a fast-forward push, with no pull request and no tag; or `main` is its only long-lived branch, so it prepares the release on a `release/X.Y.Z` branch) moves `/open-pr` and keeps `.claude/skills/release/SKILL.md`: with no `.claude/release.md`, the user-level skill follows the project's own. Then step 2 below does not apply, step 4 leaves that skill in place, the commit of step 4 names `/open-pr` only, and the checker in step 9 prints a `NOTE:` for it. Say so in your report, with the sign you saw.

**The branch.** Otherwise create `git checkout -b chore/user-level-pipeline` and do the rest there. The move ships through `/open-pr`, not by hand: its first run on this branch, with the new files, is the test of the move, so leave the push to it. Where git ignores `.claude/` (`git check-ignore -q .claude/open-pr.md` exits 0) the project keeps it local on purpose: the files below still change, but git sees only `CLAUDE.md`, so only that is committed, and git keeps no copy of what you delete. Before you delete anything, copy the folder aside with `cp -R .claude "$(mktemp -d)/claude-before"` and name that folder in your report.

1. Copy `$KIT/template/dot-claude/open-pr.md` to `.claude/open-pr.md`. Do not fill its slots from the sheet: lift the stack-specific text out of the project's `.claude/skills/open-pr/SKILL.md` into the section with the matching heading. Map each step of the old skill by what it does, not by its number: an old skill may start the audits in its first step, call its self-review a step of its own, or have no localization step, and the section is the one the text belongs to.
   - Pre-flight bullets after the three every project shares (branch check, status, log) go to Preflight, the lint command to Lint, the build command to Build, the test command to Test, and the localization check to Localization.
   - The audit matrix (which changed files run which auditors, the cap on auditors, what a small diff skips) and any self-review checklist go to Reviews, in whatever step the old skill had them.
   - The rows of the docs table go to Docs under the header, and the sub-bullets of the PR body's checks to Verification as top-level bullets. The two rows every project shares (commands or stack changed, a lesson worth keeping) are in the skill and need no table, so a project whose old skill had no docs step, or only those two rows, gets no Docs section.
   - A command that fails on this machine for a reason outside the project (a simulator the old skill names is no longer installed, for one) is carried over as it is and named in `## Guesses`: which device the project builds for is the user's call. Do not put another device in its place.
   - Text that only repeats what the user-level skill does (committing, triaging the diff size, launching auditors, fixing findings, pushing, the PR body, the changelog line, the report) stays out: read `$KIT/global/skills/open-pr/SKILL.md` to see what that is.
   - The sentence in the old skill's opening that names an argument goes into the opening paragraph.
   - A step the project never had (2 to 5, 6b and 8) gets no section, and the opening paragraph says it is dropped, one sentence for each, in place of the marker: "There is no step 5, because this project has no localization." The changelog step (10) has no section to leave out, so a project with no `CHANGELOG.md` says "There is no step 10, because this project keeps no CHANGELOG.md.". Together the sections and these sentences mean the move starts no step that the project never ran.

   Then resolve the markers and delete empty sections as steps 3d and 5 say.
2. When the project has `.claude/skills/release/`, do the same with `$KIT/template/dot-claude/release.md`: step 1's version lines go to Version, the source-folder grep of step 2 to TODO gate (the shared-TODO grep is the skill's), step 4 to Audit, step 8 to Distribution. A lint or build gate that the old skill ran over the whole tree before its audits goes to the head of Audit, because the user-level skill's step 3 runs the tests only. A project with no release skill gets no `.claude/release.md`.
3. The project skill may hold text that is not stack-specific and that the user-level skill lacks (a step the project added, a gate it tightened, a question it asks the user, a hotfix procedure). It has no place in the two files: name each such piece in your report instead of dropping it, and where the piece is a rule of this project, also put it in `.claude/rules/` or `CLAUDE.md` as step 5 does.
4. Delete the project's `open-pr`, `release` and `show-todo` skills, those it has (`git rm -r .claude/skills/open-pr .claude/skills/release .claude/skills/show-todo`, with `rm -r` where git ignores `.claude/`). In `CLAUDE.md`, point "Release Workflow" at `.claude/release.md` (or delete the section when there is no release flow) and add the Shipping bullet of `$KIT/template/CLAUDE.template.md` under "How to work". In a project with no `.claude/release.md`, the bullet names `/open-pr` and `.claude/open-pr.md` only, and says in a few words how the project releases instead (its own `release` skill, or a promotion after each merge). Check that the "PRs target" line and the TODO line exist, because the user-level skills stop without them. A missing "PRs target" line names the integration branch from Start, in the template's wording. A missing TODO line names the TODO file and this project's section in it, as the project's own `add-todo` or `show-todo` copy and any `TODO.md` show; a project with no TODO file says so in one line, such as "**TODO**: this project keeps no TODO file." Commit this unit as `chore: move /open-pr and /release to the user-level pipeline`.
5. **Project copies of user-level skills.** A `.claude/skills/<name>` whose name is a folder of `$KIT/global/skills/` (the same names as `~/.claude/skills` after the restore), such as `implement`, `merge-it`, `post-merge`, `add-todo`, `push` or `fix-audits`, never runs: the user-level skill of the same name wins. Compare each copy with `$KIT/global/skills/<name>/SKILL.md`. Text that names this project's docs (a file path, a module doc, a changelog rule) goes to the Docs section of `.claude/open-pr.md` as table rows. A project rule (a branch name, a check the project insists on) goes to `.claude/rules/` or `CLAUDE.md`. Whatever is left is named in your report. Then delete the copy (`git rm -r`, or `rm -r` where git ignores `.claude/`) and commit as `chore: delete project copies of user-level skills`. A skill whose name is not in `$KIT/global/skills/` (a project's own `translate` or `sim-check`, a pack skill) stays.
6. **Rules.** In each `.claude/rules/*.md`, the frontmatter keys `globs:` and `description:` become one `paths:` list with the same patterns, and any other key (`alwaysApply`, for one) goes: Claude Code reads only `paths`, and it ignores the rest without a word. A rule with no frontmatter loads in every session: leave it. Check each pattern against the project's files with `git ls-files --cached --others --exclude-standard -- ":(glob)<pattern>"`. A pattern that matches nothing silences its rule, so look for what it meant (a renamed folder, a changed suffix): fix it only when the files make the right pattern plain, otherwise keep it and say so in `## Guesses`. A rule left with no live pattern at all is the case to settle: while its keys were ignored it loaded in every session, and with `paths` it never loads again. Give it a pattern that matches the files its text is about (the route handlers the app really has, for a rule on API routes), and name the change in `## Guesses`. git does not expand `{ts,tsx}`, so test each alternative alone. The result looks like this:

   ```
   ---
   paths:
     - "**/*View.swift"
     - "**/*Screen.swift"
   ---
   ```

   Commit as `chore: scope rules with paths`.
7. **Hook.** A matcher in `.claude/settings.json` that still lists the removed MultiEdit tool next to `Edit` and `Write` (`Edit|Write|MultiEdit`, for one) is shortened to `Edit|Write`: remove the tool from the matcher string with the Edit tool and change nothing else in the hook. Commit as `chore: drop the removed MultiEdit tool from the hook matcher`.
8. **`.claude/test-commands`**, when the project lacks it: copy `$KIT/template/dot-claude/test-commands` and replace its last line, the `[kit:` marker, with the `## Test commands` lines of the project's sheet (`$KIT/stacks/<stack>/STACK.md`, the stack found as in step 1), filled in as step 3c says. Keep only the lines of a runner whose command this run executed and saw work. A runner you could not execute (no simulator, a missing tool) stays out, and `## Guesses` names it. When no runner ran, do not create the file. If you created it, make sure the "How to test" section of `CLAUDE.md` has the template's sentence about the `tests` agent. Commit as `chore: add .claude/test-commands`.
9. **Finish.** Read `.claude/open-pr.md` (and `.claude/release.md`) once, top to bottom, as step 7's read-through says. Each of steps 2 to 5, 6b and 8 that you left without a section, and step 10 when there is no `CHANGELOG.md`, has its dropped-step sentence in the opening paragraph, and each such sentence names a step that is really gone. Then run `"$KIT/tools/check-project.sh"` from the project's root: it must end with `project checks passed`. A `NOTE:` line saying the project keeps its own `/open-pr` means the old skill is still in place: delete it (step 4), or, for a project that ships its own way, you should have stopped at Start. A `WARN:` line about a rule's pattern needs a look, not a fix. A unit with nothing to commit (git ignores `.claude/`, or the project had no such file) gets no commit. Do not push. End your report with two sections: `## Not carried over`, each piece of the old skills (`open-pr`, `release` and the copies) that has no place in the new files, with where it went or why it was dropped, and `## Guesses`, every place where the project or this section left you to choose and what you did, or "none".

## New machine restore

`global/` is a snapshot of the machine-level config in `~/.claude`. To give a fresh machine, or another person's account, this whole setup:

1. Install what the scripts and hooks need: `brew install jq gh` (and `gh auth login`). `tools/restore.sh` stops without `jq`.
2. From the kit checkout, run `tools/restore.sh`. It installs what the machine lacks (`CLAUDE.md`, which the kit stores as `global/CLAUDE.global.md`, then `settings.json`, each hook, each skill folder, each agent), skips what is identical, and keeps whatever of yours differs, naming it on a `kept yours:` line, so it never clobbers a config that already exists. On a fresh account that plain run installs everything. On an account that already has its own `CLAUDE.md` or `settings.json` it leaves those two in place, and the setup is then incomplete, because the workflow, the permissions and the hooks live in them: run `tools/restore.sh --replace` there to get all of it. Nothing the kit lacks is deleted. `--replace` moves a differing unit to `backups/kit-<timestamp>/` in the config folder and installs the kit's copy; your `model` and `autoMode` in `settings.json` stay. `--dry-run` prints what would happen and writes nothing. `CLAUDE_CONFIG_DIR` points it at another config folder. The user-level skills read four things from a project's `CLAUDE.md`: the "PRs target" line (the integration branch), the TODO line (the file and the platform section), the "Backend" section (the companion repo, which `/merge-it` merges first) and, optionally, a "Promote after merge: `<from>` to `<to>`" line, which `/merge-it` acts on after every merged PR and which a repo without it never gets.
3. Install the tools of the stacks you work on, because a project's format-and-lint hook does nothing without them:
   - iOS: `brew install swiftformat swiftlint`
   - Backend (Supabase): `brew install deno supabase`
   - Android: `brew install ktlint` (it pulls in `openjdk`); the Android SDK comes with Android Studio, with `ANDROID_HOME` pointing at it
   - Web: nothing machine-wide; the hook runs the project's own Prettier and ESLint from `node_modules/.bin`, so run `npm ci` (or the project's equivalent) in each project
4. Marketplaces + plugins (settings.json already carries `enabledPlugins` and `extraKnownMarketplaces`; these shell lines register the marketplaces and install the plugins). Axiom is the one plugin the snapshot switches on, besides the Touch Bar ones:
   - `claude plugin marketplace add CharlesWiltgen/Axiom` (axiom), then `claude plugin install axiom@axiom-marketplace`
   - `claude plugin marketplace add DietrichGebert/ponytail` (ponytail), then `claude plugin install ponytail@ponytail`
   - `claude plugin marketplace add alirezarezvani/claude-skills` (claude-code-skills)
   - Optional, for Android work: `claude plugin marketplace add android/skills`, then `claude plugin install android-skills@android-skills`
   - Optional: the snapshot lists these as installed and switched off, so install one only to use it, with `claude plugin install <name>@claude-plugins-official`: `claude-code-setup`, `figma`, `frontend-design`, `supabase`, `superpowers`, `vercel`. ponytail above is switched off too
5. Touch Bar hooks are optional: without `~/Applications/ClaudeTouchBar.app` (or the path in `CLAUDE_KIT_TOUCHBAR_APP`), `tools/restore.sh` leaves out every hook, status line, plugin and marketplace entry of `settings.json` that names it.
6. Per-project memory (`~/.claude/projects/*/memory/`) is NOT in this kit. A repo that keeps its memory in the repo (`memory/`) links the harness dir to it with the template's `scripts/setup-memory-symlink.sh`; run that script by its absolute path after cloning. Running it again is safe: it keeps a correct link, replaces a link to another folder, and backs up a real folder under a dated name.
7. No effort alias: `settings.json` persists `high` per model (`modelSettings`), and `--effort` or `CLAUDE_CODE_EFFORT_LEVEL` would override it, the env var even over agent `effort` fields. Leave `~/.zshrc` without one.
8. `second-opinion` runs on Fable, so its first request on a new machine may show the usage-credits consent prompt.

## Updating the snapshot

When `~/.claude` config changes meaningfully (new hook, new global rule), refresh `global/` from the live files and push:

```bash
tools/snapshot.sh
```

It copies `CLAUDE.md` to `global/CLAUDE.global.md` (the `drift:` lines still call it `CLAUDE.md`, the config's name), writes `settings.json` through jq, and syncs `hooks/*.sh`, `skills/` and `agents/` (an entry removed from the live config is removed here). `synced/` in `skills/` holds the claude.ai account skills and stays out. Two keys of `settings.json` belong to the machine and never travel: `autoMode` holds machine-local environment notes and is left out, and `model` keeps the value `global/settings.json` already has, whatever model the live config selects. `CLAUDE_CONFIG_DIR` points the script at another config folder.

`tools/snapshot.sh --check` changes nothing: it prints one `drift:` line per path whose live copy differs from `global/`, or `no drift`, and exits 1 on drift. Run it after `tools/restore.sh --replace` to confirm the machine matches the kit.

The flow also runs the other way. A reviewed change is made in `global/`, ships through a PR, and `tools/restore.sh --replace` installs it on the machine after the merge.
