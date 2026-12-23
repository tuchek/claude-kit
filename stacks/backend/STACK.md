# Stack: Backend (Supabase)

A Supabase project repo: SQL migrations, RLS policies, Deno edge functions and the API contract types the clients share. It is also applied as an add-on when an app repo (iOS, web, Android) holds `supabase/` itself, and its `## Client repos` section serves an app repo whose Supabase project lives in a sibling repo. Any other backend (Rails, Node, Firebase, plain Postgres) takes SETUP's no-sheet path.

Source: pulse-backend, December 2026. Its CLI commands were checked against Supabase CLI 3.5.0 and Deno 2.9.8.

## Detect

Signals: `supabase/config.toml` (CLI 3.5's `supabase init` writes `supabase/config.jsonc`, and `config.json` is read too), `supabase/migrations/` or `supabase/functions/` in the repo root. Three installs use this sheet:

- **Standalone**: no app manifest (`*.xcodeproj`, `Package.swift`, `package.json` with a frontend, `settings.gradle(.kts)`). Core plus this sheet. PRs target `main`: this stack has no `development` branch by default. The core's "Backend" section and "Backend check" bullet describe a client's companion backend, so both are deleted here.
- **Add-on**: an app repo that holds `supabase/` itself. Apply the app sheet's slots first and this sheet's after them, and merge this hook into the app's `hooks.PostToolUse` list. Every slot body below says which files it covers and stands on its own, so it can follow the app's text in the same step. `{{DEFAULT_BRANCH}}` is the app's.
- **Client of a sibling backend**: the app repo's Supabase project lives in another repo (`{{BACKEND_REPO}}`). Apply only `## Client repos` below, not the slots.

Flavors inside an install: a repo with no `supabase/functions/` yet keeps every slot (the build, lint and deploy checks run only when a function changed); a repo that keeps no shared API contract types skips `rules/api-contracts.md` and drops the contracts folder wherever a slot body or command names it (the hook keeps the default folder, where it matches nothing).

Ask the user only what the files cannot tell, in SETUP's one message: the Supabase project ref (for `.mcp.json`; the `ref` field of `supabase/.temp/linked-project.json` holds it once the repo is linked), the folder of the shared API contract types if there is one, and the client repos that call this backend.

The rules and `/new-migration` assume one shared remote project linked with `supabase link`, no local Supabase stack and no preview branches. They carry a `[kit:]` marker where that matters: when the repo runs a local stack or uses preview branches, resolve those markers by rewriting the affected text for the real setup, and say so in the report.

## Commands

| Token | Default |
|---|---|
| `{{BUILD_CMD}}` | `deno check supabase/functions/*/index.ts` |
| `{{LINT_CMD}}` | the two lines below |
| `{{TEST_CMD}}` | none (no automated suite) |

```
deno fmt --check supabase/functions {{CONTRACTS_DIR}}/*.ts
deno lint supabase/functions {{CONTRACTS_DIR}}
```

The defaults are the same for a repo with no code yet: `/open-pr` step 3 runs the build only when something under `supabase/functions/` changed, so an empty `supabase/functions/` never reaches the command. The `{{CONTRACTS_DIR}}/*.ts` argument limits `deno fmt` to the type files, because it would format Markdown in that folder too; a glob that matches no file fails the command, so drop the argument while the folder holds no `.ts` file.

A repo that already has a Deno suite (`deno test` finds test modules) sets `{{TEST_CMD}}` to `deno test` (with the permission flags the suite needs, exactly as the project runs it), keeps the core's code block under "How to test" instead of the text below, and puts "run `deno test` and verify all tests pass" ahead of the evidence list in the `open-pr.test` body.

What goes into CLAUDE.md beside each command (an add-on install puts these lines under the app's, labelled Supabase).

How to build, after the command:

````text
Type-checks the edge functions. Migrations have no build step: `/new-migration` applies each one with `supabase db push --remote --yes`.
````

How to lint, after the commands:

````text
SQL and Python have no linter here.
````

How to test, replacing the code block:

````text
No automated suite: `deno test` finds no test modules. A PR is verified by `supabase migration list --remote` showing no drift, the advisor gate in `/new-migration`, and calls to the changed RPCs and functions the way the clients make them (`/open-pr` step 4).
````

When the repo already has its own documented command for one of the three (a `deno.json` task, a CI workflow), use it instead of the default.

## Tokens

| Token | Meaning | Fill from |
|---|---|---|
| `{{CONTRACTS_DIR}}` | Folder of the shared API contract types, in lower case because the hook compares lowercased paths | the repo, default `docs/api-contracts` |

## Files

| Source (in this folder) | Destination | When |
|---|---|---|
| `dot-claude/settings.json` | `.claude/settings.json` | always; in an add-on install merged into the app's hook list |
| `dot-claude/rules/supabase-migrations.md` | `.claude/rules/supabase-migrations.md` | always |
| `dot-claude/rules/edge-functions.md` | `.claude/rules/edge-functions.md` | the repo holds or plans `supabase/functions/` |
| `dot-claude/rules/api-contracts.md` | `.claude/rules/api-contracts.md` | the repo keeps shared API contract types in `{{CONTRACTS_DIR}}` |
| `dot-claude/skills/new-migration/SKILL.md` | `.claude/skills/new-migration/SKILL.md` | always |

What this sheet has the installer remove after the core copy (SETUP step 3a):

- **`.claude/release.md`**: removed, and the "Release Workflow" section of CLAUDE.md with it. PRs target the default branch and nothing is promoted or distributed, so the three `release.*` slots are `none`. When the repo does have a `development` branch (step 1 finds one, or the user wants one), keep `.claude/release.md` and resolve its three slots by judgment instead, as for a stack with no sheet: a Supabase repo has no version file or store, so the version is the `CHANGELOG.md` heading and the tag, the audit is `/code-review high` plus `/security-review` over the whole `main...development` diff, and the distribution checklist lists the migrations to apply and the functions to deploy.

Optional pack, offered and never run by `/open-pr`: `packs/supabase-pentest/` (SETUP's packs step). The 23 skills probe the live project and one creates a test user, so install them only when the user asks for security audits.

## MCP

Keep core's `supabase` entry (Supabase's hosted server, with `project_ref` and `read_only=true` in its URL) and fill `{{SUPABASE_PROJECT_REF}}` from the user, or delete the entry. It takes no token: the user signs in once, with `/mcp`, `supabase`, Authenticate, and chooses the organization that holds the project. Keep `read_only=true`: schema changes go through migration files only, and the server's `execute_sql` then cannot write. It sees structure (`information_schema`, `pg_policies`, `pg_get_functiondef`, `has_function_privilege`) and cannot test a write path or anything that needs `auth.uid()`, which is why `/open-pr` step 4 calls RPCs over PostgREST instead. An add-on install keeps the entry once.

## After setup

- **Tools**: `brew install deno supabase jq`. The hook needs `deno` and `jq` on PATH (it exits quietly without `deno`, so a missing install means no formatting and no lint on edit), and every command in `/open-pr` and `/new-migration` needs Supabase CLI 3.
- **Link the project once**: `supabase login`, then `supabase link --project-ref {{SUPABASE_PROJECT_REF}}`. The `--remote` commands and `supabase functions list` use the linked project. Read the `Target:` line the CLI prints before trusting a result.
- **CLI 3 facts the commands depend on**: it targets the local stack unless given `--remote` (`--remote` replaces `--linked`, which goes away in v4), changes a hosted project without a prompt only with `--yes`, and answers in JSON when it detects an agent (`--output-format json` pins that). It wraps every JSON result in an object: `.migrations`, `.functions`, `.results` with the key `cacheKey`. CLI 2 printed bare arrays, so the `jq` programs in `/open-pr` and `/new-migration` fail on it. It also refuses a `config.toml` that still has an `[inbucket]` section: the section is `[local_smtp]` now.
- **Ignore the CLI's scratch folder**: `/new-migration` writes advisor snapshots to `supabase/.temp/`. `supabase init` writes a `supabase/.gitignore` that ignores `.temp`: confirm it is there, and create it with the one line `.temp` when it is missing.
- **Add-on in a web repo**: the web hook formats and lints every `.ts` file under the project, so it would also run Prettier and ESLint on Deno functions, at the same time as this hook runs `deno fmt` and `deno lint` on them. Add `supabase/functions/` and `{{CONTRACTS_DIR}}/` to `.prettierignore` and to ESLint's ignore list: the web hook passes `--no-warn-ignored`, so an ignored file is skipped without an error.
- **Smoke test**: write `var x = 1` into `supabase/functions/smoke/index.ts`, pipe `{"tool_input":{"file_path":"<repo>/supabase/functions/smoke/index.ts"}}` into the hook command with `CLAUDE_PROJECT_DIR=<repo>`, and expect exit 2 with `no-var` on stderr. Delete the file afterwards.
- **PR check**: write `.github/workflows/checks.yml`, also when the project has no CI yet. Skip it when `origin` is on another host than GitHub or there is no `.ts` file to check yet. In an add-on install whose app already has this file, add the Deno setup step and the three commands to its job instead.

  ```yaml
  name: checks

  on: pull_request

  permissions:
    contents: read

  concurrency:
    group: checks-${{ github.event.pull_request.number }}
    cancel-in-progress: true

  jobs:
    checks:
      runs-on: ubuntu-latest
      timeout-minutes: 10
      steps:
        - uses: actions/checkout@v7
        - uses: denoland/setup-deno@v2
          with:
            deno-version: v2.x
        - run: deno fmt --check supabase/functions {{CONTRACTS_DIR}}/*.ts
        - run: deno lint supabase/functions {{CONTRACTS_DIR}}
        - run: deno check supabase/functions/*/index.ts
  ```

  The three commands are the ones of `{{LINT_CMD}}` and `{{BUILD_CMD}}`: write what the project's `CLAUDE.md` holds, and drop a path or a line that matches no file yet. Run each in a fresh clone first, and name the workflow in your report: on a private repo its runs use the account's GitHub Actions minutes.
- **Axiom off**: the kit's global settings enable the Axiom plugin, which is for Apple platforms. Unless this repo also builds for one (an add-on install beside an iOS or macOS app keeps it), switch it off for the project:

  ```bash
  jq '.enabledPlugins["axiom@axiom-marketplace"] = false' .claude/settings.json > .claude/settings.json.new && mv .claude/settings.json.new .claude/settings.json
  ```

## Client repos

For an app repo whose Supabase project lives in a sibling repo at `{{BACKEND_REPO}}`, the installer reads this section instead of the slots and adds two things to the app repo.

**Pre-plan rows.** Append these two rows to the app's pre-plan table, in that table's column order, and the install line after it. When the package also has backend work, invoke its Supabase row too, as a second skill.

| Area | Skill |
|------|-------|
| Supabase schema, RLS, RPCs, edge functions | `supabase` |
| Postgres queries, indexes, RLS performance | `supabase-postgres-best-practices` |

Both skills are installed per machine, not committed: `npx skills add supabase/agent-skills -s '*' -a claude-code -y` writes them into `.claude/skills/` and records them in `skills-lock.json`.

That sentence goes after the table. When the app repo tracks `.claude/skills/` in git, also add the three lines `.claude/skills/supabase/`, `.claude/skills/supabase-postgres-best-practices/` and `skills-lock.json` to its `.gitignore`, with the two folders named exactly: a `supabase*` pattern would also hide the pentest pack's skills.

**Backend check.** The Preflight section of core's `.claude/open-pr.md` already carries the bullet, with `supabase migration list --remote` run from `{{BACKEND_REPO}}`. Keep it, and in its marker name the paths in the app repo whose change means a schema change: the live networking or service layer, the generated database types, the files that decode backend responses.

## Slots

### claude.pre-plan

For work on the Supabase side (schema, RLS, RPCs, edge functions, SQL queries) invoke the single most relevant skill below before writing a plan or SQL; a second only if the first cross-links to it. The global `/implement` reads this table.

| Area | Skill |
|------|-------|
| Supabase schema, RLS, RPCs, edge functions | `supabase` |
| Postgres queries, indexes, RLS performance | `supabase-postgres-best-practices` |

Both skills are installed per machine, not committed: `npx skills add supabase/agent-skills -s '*' -a claude-code -y` writes them into `.claude/skills/` and records them in `skills-lock.json`. [kit: when `.claude/skills/` is tracked in git, add the three lines `.claude/skills/supabase/`, `.claude/skills/supabase-postgres-best-practices/` and `skills-lock.json` to `.gitignore` and write "Both are in `.gitignore`." here; otherwise delete this marker. Name the two folders exactly: a `supabase*` pattern would also hide the pentest pack's skills]

### claude.conventions

- **Migrations**: use the `/new-migration` skill and never write a migration freehand. The file is `{YYYYMMDDHHmmss}_{descriptive_name}.sql` with a unique timestamp. Never edit an applied migration: a new change means a new migration file. Apply each one right after creating it with `supabase db push --remote --yes` (a hosted change runs without a prompt only with `--yes`) and never leave an unapplied migration in a PR. The rules are in `.claude/rules/supabase-migrations.md`
- **Remote flag**: Supabase CLI 3 targets the local stack unless given `--remote`, so every command that reads or changes the hosted project carries it. Run `supabase migration list --remote` before and after every change, and read the `Target:` line the CLI prints before trusting a result. The linked project is `{{SUPABASE_PROJECT_REF}}`
- **Edge functions**: commit the change, then `supabase functions deploy <name>`: `/open-pr` step 1 counts a deploy older than the function's last commit as missing. Secrets live in the Supabase Dashboard and are never committed
- **API contracts**: when the schema changes, update `{{CONTRACTS_DIR}}/` in the same PR (`.claude/rules/api-contracts.md`)
- **Client repos**: [kit: name the repos that call this backend]. Check them for callers before changing an RPC, a column or an edge function's request or response: they decode it as written

### claude.quality

- **deno fmt and deno lint on edit**: when Edit or Write saves a `.ts` file under `supabase/functions/` or `{{CONTRACTS_DIR}}/`, in this checkout or in a worktree under `.claude/worktrees/`, the `PostToolUse` hook in `.claude/settings.json` formats it with `deno fmt`, then lints it with `deno lint` and exits 2 on a violation, which hands the output to Claude: fix the code, never add a `deno-lint-ignore` comment. Files outside those folders and outside this repo (a scratchpad script, for one) are skipped. The path comparison ignores letter case, because a session may see this folder under two spellings of its path (`.../Desktop/Repos/...` and `.../desktop/repos/...`), and a case-sensitive comparison would silently skip every file. The hook exits quietly when `deno` is not on PATH. A hook gets the edited path as JSON on stdin (`tool_input.file_path`); Claude Code sets no `$CLAUDE_FILE_PATHS`. Bash edits (`sed`, heredocs) and shell redirects skip the hook, so edit these files with Edit or Write. Migrations, Markdown and Python are never formatted. `/open-pr` step 2 checks the changed files with the same commands, which catches a hook that stopped running

### open-pr.preflight

- **Migrations applied** (when the repo holds `supabase/migrations/`): every local migration must be on the remote, and the remote must hold none the repo lacks:

  ```bash
  supabase migration list --remote --output-format json 2>/dev/null \
    | jq -er 'if .error then error("CLI failed: \(.error.code): \(.error.message)")
        else (.migrations | map(select((.local // "") == "" or (.remote // "") == ""))) as $drift
          | if ($drift | length) == 0 then "in sync: \(.target.project_name // .target.kind) \(.target.environment // "")"
            else ($drift[] | "drift: local \((.local | select(. != "")) // "-"), remote \((.remote | select(. != "")) // "-")") end end'
  ```

  It must print `in sync: [kit: the text this command prints after "in sync:" for the linked project, its name and environment. Run the command once in the linked project and copy it; ask the user when the project is not linked yet]`. A `CLI failed` error carries the CLI's own error, and no output at all (exit 4) means the CLI printed nothing: run it again without `2>/dev/null` to see why. A local-only migration from this branch was never applied: finish it with `/new-migration` steps 5 and 6 (`supabase db push --remote --yes`, then the advisor gate) and check again. A remote-only version whose file is in another open PR of this repo (`gh pr list --state open --json number,files`) is that PR's pushed migration, not drift (`.claude/rules/supabase-migrations.md`, Shared Remote Database): name the PR in Verification and go on. Any other drift: stop and report it; never paper over it with a new migration. A branch stacked on another open migration branch gets its PR opened in step 9 with `--base <that branch>`: say so in the Summary.
- **Edge functions deployed** (when the repo holds `supabase/functions/`): each function this branch changed must be deployed after the branch's last commit to it, not merely after the branch left `{{DEFAULT_BRANCH}}`, or a change made after an earlier deploy slips through. List the branch's commits per function with their times, next to the deploy times:

  ```bash
  for fn in $(git diff {{DEFAULT_BRANCH}}...HEAD --name-only -- supabase/functions | cut -d/ -f3 | sort -u); do
    git log --format="$fn %ct %h %s" {{DEFAULT_BRANCH}}..HEAD -- "supabase/functions/$fn"
  done
  supabase functions list --output-format json 2>/dev/null \
    | jq -r '.functions[] | "\(.slug) v\(.version) \(.updated_at / 1000 | floor)"'
  ```

  A changed function missing from the list, or with a commit newer than its deploy, is not running the branch's code: stop and report it. Deploying belongs to the implementation (CLAUDE.md), never to this skill. A commit that only ran `deno fmt` needs no deploy: say so in Verification. Put each changed function's version and deploy time in Verification.

### open-pr.lint

Check the changed `.ts` files under `supabase/functions/` and `{{CONTRACTS_DIR}}/`, and compile the changed Python scripts. Skip a line when the PR changed no file of its kind:

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- 'supabase/functions/*.ts' '{{CONTRACTS_DIR}}/*.ts' | xargs deno fmt --check
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- 'supabase/functions/*.ts' '{{CONTRACTS_DIR}}/*.ts' | xargs deno lint
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- 'scripts/*.py' | xargs python3 -m py_compile
```

`deno fmt --check` must report every file formatted: the PostToolUse hook formats each such file written with Edit or Write, so a flagged file was edited another way (Bash, a shell redirect) or the hook stopped running. Run `deno fmt` on the flagged files and commit them as `chore: apply deno fmt`. `deno lint` must report no problems: fix the code, never add a `deno-lint-ignore` comment. SQL has no linter here: `/new-migration`'s self-check and the advisor gate cover it.

### open-pr.build

If anything under `supabase/functions/` changed, type-check every function:

```bash
deno check supabase/functions/*/index.ts
```

Migrations have no build step; step 1 checked that they are applied.

### open-pr.test

For changes under `supabase/` there is no automated suite. Gather the evidence for the PR body instead, skipping what the PR does not touch:

- **Advisors**: for each migration in this branch, the advisor gate's result from `/new-migration` (its step 8 report): the before and after counts and each new finding with its outcome. When that report is not in this session, run the comparison from `/new-migration` step 6 again against `supabase/.temp/advisors-before.json`, and name that baseline's time (`ls -l supabase/.temp/advisors-before.json`). A new ERROR or WARN that the approved plan did not choose stops the PR.
- **Client path**: call every RPC, table or grant the branch changed the way the clients do, over PostgREST (`<project url>/rest/v1/rpc/<name>` for an RPC, `/rest/v1/<table>` for a table) with the publishable key in the `apikey` header (Supabase MCP `get_project_url` and `get_publishable_keys`). That is the anon path. The MCP `execute_sql` runs read-only and checks structure only (`has_function_privilege`, `pg_policies`, `pg_get_functiondef`), and an RPC granted only to `anon` and `authenticated` fails from it, and from `supabase db query --remote`, with `permission denied for function`. What needs a signed-in user goes in the Test Plan.
- **Edge functions**: call each changed function's deployed URL for the behavior the PR changed.

A PR with no migration and no function change (docs, scripts, the Claude setup) has nothing to run here: say so in Verification.

### open-pr.localization

none

### open-pr.reviews

For a diff under `supabase/` or `{{CONTRACTS_DIR}}/`, first note whether a migration adds or changes an RLS policy, a `GRANT` or `REVOKE`, a `SECURITY DEFINER` function or a storage policy, and whether an edge function changes how it checks its caller. Then pick:

- Always invoke `/code-review high` with this branch as the target, so it reviews `{{DEFAULT_BRANCH}}...HEAD`. Never `max` or `ultra` unless the user asks.
- Also invoke `/security-review` when any of those security changes is in the diff.
- Never the `supabase-*` pentest skills here: they probe the live project, and one creates a test user. They run only when the user asks for them.

None of these is skipped by the diff-size gate in 6a: a one-line RLS or grant change is the small diff that most needs a review. They are review skills, not auditor agents, so 6c has nothing to launch in the background for them.

An applied migration is immutable, so the fix for a finding in one is a new migration made with `/new-migration`, applied before the PR opens. Run step 1 again after it, so the new migration is checked as applied.

### open-pr.docs

| Column, table or view added, removed or renamed | `{{CONTRACTS_DIR}}/<domain>.ts` (`.claude/rules/api-contracts.md`) |
| RPC added, or its arguments or returned columns changed | `{{CONTRACTS_DIR}}/<domain>.ts` and [kit: the repo's per-domain client query docs, if it keeps any; otherwise delete this half] |
| Table, RPC, policy or index added or changed | [kit: the repo's schema reference file, and any client repo that copies it, if it keeps one; otherwise delete this row] |
| Edge function added, or its request or response changed | `{{CONTRACTS_DIR}}/<domain>.ts` |

### open-pr.verification

- **Migrations**: the step 1 check (`supabase migration list --remote` in sync, or the drift and the open PR that explains it), and each migration by name as `<timestamp>_<name>`
- **Advisors**: step 4's before and after counts and each new finding with its outcome, or "No migration"
- **Edge functions**: the lint and `deno check` results when functions changed, and each changed function's deployed version and time
- **Client path**: the RPC, table and function calls from step 4 and their results

### release.version

none

### release.audit

none

### release.distribution

none
