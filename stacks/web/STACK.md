# Stack: Web

Websites and web apps: a React or Next.js (App Router) app, an Astro site, or a static site with no tooling. The sheet covers the pre-PR pipeline (changed-file lint, build, test, review), the Prettier and ESLint hook, the `/verify` recipe for a rendered check, a PR check on GitHub, four auditors for React and Next.js code, and a Supabase add-on for apps that use it. A repo that also holds `supabase/` (migrations, edge functions) takes the backend sheet as well.

Source: Magrathea-IT (astro), pulse-web (react-next, Supabase) and idlehandstv-web (static), December 2026.

## Detect

| Signal | Flavor |
|---|---|
| `astro` in the dependencies of `package.json` | `astro` |
| `next` or `react` in the dependencies of `package.json` | `react-next` |
| no `package.json`, or one with no `build` script, and `index.html` or other HTML pages | `static` |

Test in that order: an Astro project with React islands lists `react` too.

A React app without `next` (Vite, for one) takes `react-next` with three exceptions: no `rules/api-routes.md`, no `nextjs-correctness-auditor`, and the "Server vs Client" section of `rules/components.md` goes.

A `package.json` with none of these dependencies and no HTML pages (tooling scripts beside a backend, for one) is not a web project.

Ask the user, in SETUP's one message: the host that serves the site and the production URL. They fill the PR-check line in the Verification section of `.claude/open-pr.md` (step 9) and the checklist in `.claude/release.md`. When neither is known yet, SETUP's step 5 says how to write that down as open.

Supabase add-on: `@supabase/ssr` or `@supabase/supabase-js` in the dependencies. It adds `rules/supabase.md`, `supabase-security-auditor`, the Supabase rows and lines marked in the slots below, and the `supabase` MCP server. When the Supabase project lives in a sibling repo, the backend sheet's `## Client repos` section adds its two pre-plan rows and the backend-check paths.

## Commands

The package manager follows the lockfile: `package-lock.json` is npm, `pnpm-lock.yaml` pnpm, `yarn.lock` yarn, `bun.lock` or `bun.lockb` bun, none npm. Below, `<pm>` stands for it. The defaults are for a repo with no code yet, using the scripts a framework starter writes.

- **`{{BUILD_CMD}}`**: `<pm> run build`, the `build` script as it is. static: `# no build step: the files are served as they are`.
- **`{{TEST_CMD}}`**: `<pm> test` or `<pm> run test`, the `test` script. With no `test` script yet, write `# no tests yet`. static: `node --test <test folder>` when tests exist, otherwise `# no tests yet`. A project with a `test:e2e` script lists `<pm> run test:e2e` as a second command in CLAUDE.md's "How to test", because `/release` step 3 runs it.
- **`{{LINT_CMD}}`**: `<pm> run lint`, the `lint` script. static: `git ls-files '*.js' '*.mjs' ':!*/vendor/*' | xargs -n1 node --check`, with the project's vendored folders in the `:!` pathspec.
- **`{{SRC_DIR}}` and `{{TEST_DIR}}`**: react-next `app` (add `lib` and `components` when they exist) and `e2e` or `tests`; astro `src` for both when tests sit beside the code. Repeating the same folder is harmless: the `/release` TODO gate lists a hit twice. static takes neither: the pages sit in the repo root, so no folder pair covers the site, and the command of the TODO gate in `.claude/release.md` becomes `git grep -nF -e 'TODO(0)' -e 'TODO(1)' -- '*.html' '*.css' '*.js' '*.mjs' ':!*/vendor/*'`, with the project's vendored folders in the `:!` pathspec, as in `{{LINT_CMD}}` (`:!*/vendor/*` skips a `vendor` folder below the root only: a root-level one is `:!vendor/*`, in both commands). It reads tracked files only, so `.claude/worktrees/` and the docs that quote the markers stay out.

## Tokens

| Token | Meaning | Fill from |
|---|---|---|
| `{{FORMAT_CASE}}` | Shell `case` pattern of the files the hook formats with Prettier: the extensions joined by a bare pipe | the flavor values below |
| `{{LINT_CASE}}` | Shell `case` pattern of the files the hook lints with ESLint | the flavor values below |
| `{{FORMAT_GLOBS}}` | The same files as git pathspecs for `/open-pr`, such as `'*.ts' '*.tsx' '*.css'` | the flavor values below |
| `{{LINT_GLOBS}}` | The linted files as git pathspecs | the flavor values below |

Flavor values, one token per line. Copy each value exactly as written: the pipes are bare and nothing is escaped, and a `case` pattern with a backslash in it matches no file, so the hook would skip every edit without a word. A static site has no hook and uses none of the four.

**react-next**:

```
FORMAT_CASE   *.ts|*.tsx|*.js|*.jsx|*.mjs|*.css|*.json
LINT_CASE     *.ts|*.tsx|*.js|*.jsx|*.mjs
FORMAT_GLOBS  '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs' '*.css' '*.json'
LINT_GLOBS    '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs'
```

**astro**:

```
FORMAT_CASE   *.astro|*.ts|*.mjs|*.js|*.css|*.json
LINT_CASE     *.astro|*.ts|*.mjs|*.js
FORMAT_GLOBS  '*.astro' '*.ts' '*.mjs' '*.js' '*.css' '*.json'
LINT_GLOBS    '*.astro' '*.ts' '*.mjs' '*.js'
```

An extension may be added to both lists when the project has such files and its tools parse them (React islands in an Astro project add `*.tsx` and `*.jsx`); never remove one. List an extension only when the dependency that handles it is installed and configured, because the hook exits 2 on every edit of a linted file that ESLint cannot parse:

| Extension | Needs |
|---|---|
| `.astro` | `prettier-plugin-astro` in the Prettier config's `plugins` (Prettier 3 loads no plugin on its own) and `eslint-plugin-astro` in the ESLint config |
| `.ts`, `.tsx`, `.js`, `.jsx`, `.mjs` | an ESLint config that parses them: `typescript-eslint` for TypeScript, or `eslint-config-next` in a Next.js project |
| `.css`, `.json` | Prettier only |

## Files

| Source (in this folder) | Destination | When |
|---|---|---|
| `dot-claude/settings.json` | `.claude/settings.json` | react-next and astro, when Prettier and ESLint are both devDependencies with a config (After setup): with ESLint missing, the hook fails every edit. Never for static. SETUP merges it into an existing `settings.json` |
| `dot-claude/skills/verify/SKILL.md` | `.claude/skills/verify/SKILL.md` | every flavor |
| `dot-claude/rules/components.md` | `.claude/rules/components.md` | react-next |
| `dot-claude/rules/api-routes.md` | `.claude/rules/api-routes.md` | react-next with `next` |
| `dot-claude/rules/tests.md` | `.claude/rules/tests.md` | react-next with a test runner |
| `dot-claude/rules/supabase.md` | `.claude/rules/supabase.md` | Supabase add-on |
| `dot-claude/rules/astro-templates.md` | `.claude/rules/astro-templates.md` | astro |
| `dot-claude/agents/accessibility-auditor.md` | `.claude/agents/accessibility-auditor.md` | react-next |
| `dot-claude/agents/nextjs-correctness-auditor.md` | `.claude/agents/nextjs-correctness-auditor.md` | react-next with `next` |
| `dot-claude/agents/react-performance-auditor.md` | `.claude/agents/react-performance-auditor.md` | react-next |
| `dot-claude/agents/supabase-security-auditor.md` | `.claude/agents/supabase-security-auditor.md` | Supabase add-on |

The skills the pre-plan slot names come from `packs/vercel-web/`, not from this folder. Static sites take no rule and no auditor. The auditors carry one `[kit:]` marker each for their scan paths, and `components.md`, `api-routes.md` and `tests.md` carry one for the tools they assume: resolve them against the project. The `verify` skill is this project's recipe for the user-level `page-check`, and its markers are resolved with the site running (After setup).

## MCP

The core `.mcp.json` carries the `supabase` entry only: the workflows reach GitHub through the `gh` CLI, so no GitHub server is installed. Keep or delete:

- `astro-docs` (astro): add `"astro-docs": { "type": "http", "url": "https://mcp.docs.astro.build/mcp" }`.
- `supabase` (Supabase add-on): Supabase's hosted server, read-only, fed `{{SUPABASE_PROJECT_REF}}`. It takes no token. The user signs in once: `/mcp`, `supabase`, Authenticate, and chooses the organization that holds the project. Delete the entry without Supabase.

The file never holds a secret. A server that needs one takes it as a `${VAR}` substitution, whose value comes from the shell or from the `env` block of the gitignored `.claude/settings.local.json`.

## After setup

- **Tools**: `jq` must be on PATH (the hook reads the edited path from its stdin with it), plus Node and the project's package manager. Install the dependencies, so that `node_modules/.bin` exists: the hook exits quietly without it and nothing is formatted.
- **Prettier and ESLint** (react-next, astro): both must be devDependencies with a config, before the hook is copied. Install what is missing with the project's package manager, or leave the hook out and say so in the commit message. The plugins each extension needs are in the Tokens section.
- **Ignore files**: list `.claude/` and `.agents/` in ESLint's global ignores and in `.prettierignore`, besides build output and `node_modules`. `/build` worktrees live under `.claude/worktrees/` and each is a full checkout (with generated types once built), ESLint 9 does not skip dot-directories, and the pack skills are not project code. A generated file Prettier would rewrite goes in `.prettierignore` too: with Supabase, the file `supabase gen types` writes (a regeneration undoes any formatting), and `package-lock.json`. Not verified for this sheet: the hook runs from the main checkout, where those ignores apply, so it may skip a file edited inside a worktree, depending on where the project's ESLint version looks up its config. `/open-pr` checks the changed files either way.
- **Tailwind v4** (react-next): `prettier-plugin-tailwindcss` needs `tailwindStylesheet` in the Prettier config, set to the global stylesheet (`./app/globals.css` in a create-next-app project). Without it the plugin sorts the theme's own classes first as unknown ones.
- **Backend check** (Supabase add-on with a companion backend repo): in the Preflight section (step 1) of `.claude/open-pr.md`, the paths whose change means a schema change are the generated types file (`lib/supabase/database.types.ts`, or wherever `supabase gen types` writes) and the service layer that reads the schema. Name them in that marker.
- **Hook smoke test**: pick a linted file that is already clean and run

  ```bash
  printf '{"tool_input":{"file_path":"%s"}}' "$PWD/<that file>" | CLAUDE_PROJECT_DIR="$PWD" sh -c "$(jq -r '.hooks.PostToolUse[0].hooks[0].command' .claude/settings.json)"; echo "exit $?"
  ```

  It formats the file in place, which changes nothing in a clean one, and must print `exit 0`. `exit 2` with ESLint's output means the lint config is not ready for that file type, or the file has a violation: fix the config first. Then run it on a copy of that file with a lint violation added (SETUP's verify step shows how): it must print `exit 2`. `exit 0` there means the hook never reached ESLint: check that both `case` patterns in `.claude/settings.json` hold bare pipes, and that the ESLint config covers that file type (an empty config lints nothing and warns about nothing).
- **The `verify` skill**: fill its markers with the site running, and run each of its commands once, on two pages. It needs the user-level `page-check` skill, Node and Google Chrome. When the site cannot be started yet (no code, a missing dependency, a variable you do not have), keep the command, write "untested" beside it and say so in your report. Claude Code runs a skill named `verify` before every commit unless `includeGitInstructions` is false, as the kit's settings have it.
- **PR check**: write `.github/workflows/checks.yml`, also when the project has no CI yet. Skip it when `origin` is on another host than GitHub, when a workflow already runs on pull requests, or when there is no command to run (no code yet, or a static site with no JavaScript and no tests). This is the react-next and astro file with npm:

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
        - uses: actions/setup-node@v7
          with:
            node-version-file: .nvmrc
            cache: npm
        - run: npm ci
        - run: npm run lint
        - run: npm test
  ```

  Without a `.nvmrc`, give `node-version` and the major version the project runs on instead of `node-version-file`. Another package manager brings its own install and run commands, and its own `cache` value. A Next.js project adds `npx next typegen` and `npx tsc --noEmit` before the tests. Leave the `npm test` step out when there is no `test` script. Add the build command only when the host does not build each pull request itself (Vercel and Workers Builds do). A static site has no install: keep the checkout and Node steps without `cache`, then run the command of `{{LINT_CMD}}` and, when tests exist, `{{TEST_CMD}}`. Run each command in a fresh clone first, where no ignored file or local setting helps it pass, and name the workflow in your report: on a private repo its runs use the account's GitHub Actions minutes.
- **Axiom off**: the kit's global settings enable the Axiom plugin, which is for Apple platforms. Unless this repo also builds for one, switch it off for the project, after the hook when there is one:

  ```bash
  [ -f .claude/settings.json ] || echo '{}' > .claude/settings.json
  jq '.enabledPlugins["axiom@axiom-marketplace"] = false' .claude/settings.json > .claude/settings.json.new && mv .claude/settings.json.new .claude/settings.json
  ```

- **Static**: everything in the repo is public unless the host's ignore file hides it, and the kit adds files a site must not serve: `CLAUDE.md`, `CHANGELOG.md`, `.claude/`, `.agents/`, `.github/`, `agent_docs/`, `.mcp.json`, `scripts/` and a repo-root TODO. List each one in the ignore file (`.assetsignore` on Cloudflare Workers static assets, which also lists `.claude`, `.agents`, `CLAUDE.md`, `CHANGELOG.md` and `agent_docs` in the site this sheet came from). GitHub Pages published from a branch builds the site with Jekyll unless a `.nojekyll` file sits in the publishing source. Jekyll leaves out files and folders whose names start with `.` or `_`, so `.claude/`, `.agents/`, `.github/` and `.mcp.json` are not served, and the rest (`CLAUDE.md`, `CHANGELOG.md`, `agent_docs/`, `scripts/`, a repo-root TODO) goes under `exclude:` in `_config.yml`. With `.nojekyll` nothing is filtered, so move the site into `/docs` and publish that folder (a branch publishes its root or `/docs`). Not verified for this sheet: this Pages text is taken from the GitHub Pages and Jekyll docs, not seen in a project. For any other host, look up its ignore file or its publish-folder setting with the `docs` agent and never guess one; when the host has neither, name the files the site will serve in the final report.
- **Optional Next.js set** (react-next): pulse-web's wider pre-plan set comes from `laguagu/claude-code-nextjs-skills` through the skills CLI: `npx skills add laguagu/claude-code-nextjs-skills`. It writes `skills-lock.json` (the source record for reinstalling on a new machine), `.agents/skills/` and symlinks in `.claude/skills/`. If the user wants it, add a row to the pre-plan table for each skill they keep: `next-best-practices` (any Next.js code: components, routing, data fetching, caching, metadata; the default for App Router code), `frontend-design` (building new UI), `nextjs-seo` (metadata, sitemaps, robots, structured data), `supabase-postgres-best-practices` (Postgres query, schema and RLS design), `go` (browser smoke test after UI changes), `chrome-devtools` (live browser debugging).

## Slots

A line holding only a bold flavor label (`**react-next**:`, `**astro**:`, `**static**:`, or several joined by commas) opens text for those flavors and runs to the next label or the end of the body. Keep the text of the detected flavor, drop the other labeled text, and drop the label lines. Text before a body's first label is for every flavor. The label sits flush left on its own line, and the bullets, rows or lines of its text follow it directly.

### claude.pre-plan

Before planning or implementing web work, invoke the single most relevant skill below so the work follows current guidance instead of training-data habits. Invoke a second skill only when the task clearly spans two domains. The global `/implement` reads this table.

**react-next**:

| Skill | Invoke for |
|-------|-----------|
| `vercel-react-best-practices` | Any React or Next.js code: components, data fetching, bundle size, re-renders (default) |
| `vercel-composition-patterns` | Component structure: boolean props piling up, compound components, reusable APIs |
| `vercel-react-view-transitions` | Page transitions and animation between UI states |
| `web-design-guidelines` | Reviewing existing UI: accessibility, UX, interface polish |

The four come from claude-kit's `vercel-web` pack and live in `.agents/skills/<skill>/`, with a relative symlink from `.claude/skills/<skill>/`. A wider Next.js set is optional: `npx skills add laguagu/claude-code-nextjs-skills` installs `next-best-practices`, `nextjs-seo`, `frontend-design` and more, and `skills-lock.json` records the sources for a new machine. Add a row to the table for each skill from it that you keep.

**astro**:

| Area | Skill |
|------|-------|
| UI: pages, components, styles | `web-design-guidelines` |
| Astro APIs | none: use the Astro Docs MCP (`astro-docs`, configured in `.mcp.json`) |

`web-design-guidelines` comes from claude-kit's `vercel-web` pack and lives in `.agents/skills/web-design-guidelines/`, with a relative symlink from `.claude/skills/web-design-guidelines/`.

**static**:

| Area | Skill |
|------|-------|
| UI: pages, markup, styles | `web-design-guidelines` |

`web-design-guidelines` comes from claude-kit's `vercel-web` pack and lives in `.agents/skills/web-design-guidelines/`, with a relative symlink from `.claude/skills/web-design-guidelines/`. The `frontend-design` plugin (`frontend-design@claude-plugins-official`) is an optional addition for building new UI.

### claude.conventions

**react-next**:
- **Server Components by default**: add `'use client'` only for hooks, event handlers and browser APIs, and push it to leaf components, never onto a layout or page. `.claude/rules/components.md` has the full rules.
- **Route Handlers**: API endpoints are `route.ts` files under `app/api/`, never Pages API routes.
- **Imports**: [kit: the path alias `tsconfig.json` defines (`@/` in a create-next-app project), or delete this line]
- **File structure**: [kit: how `app/` is organized here (feature-based folders, or by route), or delete this line]
- **Supabase**: [kit: keep only when the project uses Supabase, otherwise delete this line] the server client in Server Components, Route Handlers and Server Actions, the browser client in Client Components only. `.claude/rules/supabase.md` has the rest.

**astro**:
- **Structure**: [kit: what each source folder holds (`src/pages`, `src/components`, `src/layouts`, `src/data` and so on) and where the files in `public/` go]
- **`trailingSlash`**: [kit: read it from `astro.config.mjs` and state the rule it implies, such as "internal links and canonical URLs end with `/`" for `'always'`]
- **`site`**: [kit: when `astro.config.mjs` sets `site`, write "`site` is the one source for canonical URLs and the sitemap", otherwise delete this line]
- **Templates**: `.claude/rules/astro-templates.md` holds the Prettier gotchas for `.astro` files.
- **Docs**: ask the Astro Docs MCP (`astro-docs`) for Astro APIs instead of answering from memory.

**static**:
- **No build step**: the files in the repo are the site. [kit: what each top-level folder holds, and which file lists the pages (`sitemap.xml`)]
- **Served files**: everything in the repo is public unless [kit: the host's ignore file, `.assetsignore` for Cloudflare Workers static assets] lists it. Notes, scripts and source masters go there.
- **Motion and JS**: any motion respects `prefers-reduced-motion`, and the page is complete with JS off: hidden initial states are set from JS at runtime, never in the default CSS. Keep the `prefers-reduced-motion` overrides in one block at the very end of the stylesheet, because a media query adds no specificity and placed earlier they lose to the rules they switch off.
- **Runtime requests**: [kit: whether pages may request other origins (fonts, analytics, embeds) or everything is self-hosted]

### claude.quality

**react-next, astro**:
- **Prettier and ESLint**: the `PostToolUse` hook in `.claude/settings.json` formats each file matching `{{FORMAT_CASE}}` that Edit or Write touches with Prettier, then lints the files matching `{{LINT_CASE}}` with ESLint `--max-warnings 0` and exits 2 on a violation, which hands ESLint's output to Claude: fix the code, never add an `eslint-disable` comment. ESLint does not auto-fix here. Files outside this repo (a scratchpad script, for one) are skipped. The path comparison ignores letter case, because a session may see this folder under two spellings of the same path and a case-sensitive comparison would silently skip every file. A hook gets the edited path as JSON on stdin (`tool_input.file_path`); Claude Code sets no `$CLAUDE_FILE_PATHS`, and a hook that loops over it never runs. The hook runs the binaries in `node_modules/.bin` and exits quietly when that folder is missing. Bash edits (`sed`, heredocs) and shell redirects skip the hook, so edit source files with Edit or Write. `/open-pr` checks the changed files with the same ESLint and `prettier --check` commands, which catches a hook that stopped running.
- **Generated files**: [kit: name the generated files `.prettierignore` skips (with Supabase, the file `supabase gen types` writes, because a regeneration would undo any formatting), or delete this line]

**static**:
- **No format or lint hook**: this project has no Prettier or ESLint, so nothing runs on edit. `/open-pr` checks the syntax of the changed JS with `node --check`. Never silence a finding with a suppression comment: fix the code.

### open-pr.preflight

none

### open-pr.lint

**react-next, astro**:

Same checks as `{{LINT_CMD}}`, limited to the files this branch changed:

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- {{LINT_GLOBS}} | xargs node_modules/.bin/eslint --max-warnings 0 --no-warn-ignored
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- {{FORMAT_GLOBS}} | xargs node_modules/.bin/prettier --check --ignore-unknown
```

Verify zero warnings and zero errors and fix any before proceeding. The PostToolUse hook formats and lints every file written with Edit or Write, so a flagged file was edited another way (Bash, a shell redirect) or the hook stopped running. Run `node_modules/.bin/prettier --write` on the flagged files and commit them as `chore: apply Prettier`. If none of these file types changed, skip.

**static**:

There is no linter or formatter in this project. One cheap check on what the branch changed:

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.js' '*.mjs' ':!*/vendor/*' | xargs -n1 node --check
```

`node --check` must pass for every file (syntax only). [kit: list this project's vendored folders in the `:!` pathspec so they stay out, and add its cheap copy checks here, such as banned characters in added page text, or delete this marker] Skip when no JS changed.

### open-pr.build

**react-next**:

```bash
node_modules/.bin/tsc --noEmit
{{BUILD_CMD}}
```

Verify zero type errors, then a passing build. [kit: drop the `tsc` line in a JavaScript project]

**astro**:

```bash
{{BUILD_CMD}}
```

This runs [kit: what the project's `build` script runs, such as `astro check` and `astro build`].

**static**:

There is no build step, so this step checks what the PR would publish. Everything in the repo is served unless an ignore file hides it, and a deploy cannot catch a private file. List the files this branch adds:

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=A
```

For each one, decide whether it is meant to be served. A file that is not (notes, scripts, source masters, anything with private data) must sit under a name or folder in [kit: the host's ignore file, `.assetsignore` for Cloudflare Workers static assets]. Add the entry if it is missing and commit it as `chore: keep <file> off the site`. Name the added files that will be served in the PR body's Verification.

### open-pr.test

**react-next, astro**:

```bash
{{TEST_CMD}}
```

Verify all tests pass. The command must run once and exit, so a runner in watch mode does not belong here (`vitest run`, not `vitest`). If any fail, stop and report. With no test script yet, write "no automated tests" in the PR body's Verification and name what was checked by hand.

**static**:

Run the project's test command, [kit: name it in a bash block, such as `node --test <test folder>`]. Verify all tests pass; if any fail, stop and report.

With no suite, write "no automated tests" in the PR body's Verification, and gather the evidence in the rendered check it names (step 9).

### open-pr.localization

none

### open-pr.reviews

Everything here is gated: a small diff skips it all.

- **`/code-review`** only when the user asks for it. In a past project it used up the usage limit before reporting, so it is never part of the default run.
**react-next**:
- **UI files**: when the diff touches `*.tsx` or `*.css`, also invoke `web-design-guidelines` on those changed files.
- **Auditors**: take at most 3 per PR. Walk this table against the changed files and keep the first 3 matches in the priority order security, correctness, accessibility, performance. Step 6c launches them. [kit: adjust the paths in the table to this project's layout; without Supabase delete the first row and the word "security" from the order]

| Changed files match | Auditor |
|---|---|
| `lib/supabase/**`, `lib/actions/**`, `app/api/**/route.ts`, `proxy.ts`, server data access | `supabase-security-auditor` |
| `app/**/*.tsx`, component `*.tsx` | `nextjs-correctness-auditor` |
| `app/**/*.tsx`, component `*.tsx` | `accessibility-auditor` |
| client or heavy `*.tsx` (charts, maps, animation) | `react-performance-auditor` |

**astro**:
- **UI files**: when the diff touches `*.astro` or `*.css`, also invoke `web-design-guidelines` on those changed files.

**static**:
- **UI files**: when the diff touches `*.html`, `*.css` or `*.js`, also invoke `web-design-guidelines` on those changed files.

### open-pr.docs

| Page, route or user-visible feature added, moved or removed | `README.md` (structure and pages) |
| A new area, layer, shared component or recurring pattern | `agent_docs/modules/<area>.md` (key files, structure) |
| Supabase types regenerated | [kit: the schema reference this project keeps, refreshed from the backend repo, or delete this row without Supabase] |
| Page content changed, on a site with a hand-written `sitemap.xml` | that page's `<lastmod>` in it, set to the merge date |

### open-pr.verification

**react-next, astro**:
- Lint (the changed-file ESLint and Prettier checks), `{{BUILD_CMD}}` and `{{TEST_CMD}}`, with the test count.
- The rendered check, when the diff changes a page, a style or a client script: `/verify` on the pages it touches.
- The preview URL once the host's PR check passes: [kit: where it appears and what the host is (a Vercel bot comment, a Workers Builds check)]. Until then write "pending" and say what stays unverified until it appears. Once it is up, `curl -sI` it for 200.
**static**:
- Lint (step 2), the tests and their count, the added files that will be served (step 3), and the rendered check: `/verify` on the pages the diff touches. List what stays unverified, for example Safari, Firefox or a phone.

### release.version

**react-next, astro**:
`version` in `package.json` is the last released version (`0.0.1` before the first release). Propose the next semantic version from the `[Unreleased]` entries in `CHANGELOG.md`.
Step 5 sets it with `npm version X.Y.Z --no-git-tag-version`, which updates `package.json` and `package-lock.json` and creates no tag. [kit: with a package manager other than npm, write its equivalent, or edit `version` in `package.json` by hand]
**static**:
A static site with no `package.json` has no version file: the tag is the version. Read the last one with `git describe --tags --abbrev=0` (`0.0.0` when there is none) and propose the next from the `[Unreleased]` entries in `CHANGELOG.md`. Step 5 has nothing to write beyond the changelog heading.

### release.audit

Over `main...{{DEFAULT_BRANCH}}`: an inline review of the diff against the plans of the PRs it holds, because a PR under the size gate had no reviewer, plus `web-design-guidelines` on the UI files that `/open-pr` step 6b names, changed in that range. `/code-review` only when the user asks.

**react-next, astro**:

Run these gates before those reviews: `{{LINT_CMD}}` over the whole tree and `{{BUILD_CMD}}` must pass, because `/open-pr` lints changed files only. Any failure stops the release.

**react-next**:

Also run the auditors that `/open-pr` step 6b would pick for the files changed in that range, launched as in step 6c.

**static**:

Run this gate before those reviews: `{{LINT_CMD}}` must pass over the whole tree, because `/open-pr` checks changed files only. Any failure stops the release.

### release.distribution

Merging the release PR deploys production through [kit: the host and how it deploys, such as Vercel or Workers Builds building `main`]. Print this checklist for the user:

1. [kit: the host dashboard: the production build for the merge commit finished green]
2. Run these checks on the live URL (`<url>`: [kit: the production URL, and replace every `<url>` below with it]):
   - `curl -sI <url>/` returns 200 with the security headers the project sets.
   - `curl -sI <url>/<a path that does not exist>/` returns 404.
   - The `www.` form of `<url>`, when the project serves one, returns 301 to `<url>` with the path and query kept.
   - The `http://` form of `<url>` redirects to https.
3. A push to `{{DEFAULT_BRANCH}}` updates its preview at [kit: the host's branch URL pattern], and `curl -sI` on it returns 200.
4. At launch (the first release with real content): submit the sitemap to Google Search Console and Bing Webmaster Tools.
5. On a phone: [kit: a flow worth a manual look, such as the contact link opening a mail app with the address filled in]

**react-next**:

The sitemap in item 4 is `<url>/sitemap.xml`, which an `app/sitemap.ts` serves.

**astro**:

The sitemap in item 4 is `<url>/sitemap-index.xml`, which `@astrojs/sitemap` writes.

**static**:

The sitemap in item 4 is `<url>/sitemap.xml`. Add a check that each file the ignore file hides answers 404 (`curl -sI <url>/CHANGELOG.md`), so a broken entry cannot publish a private file.
