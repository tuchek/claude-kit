# Stack: Web

Stub from the skeleton commit: the `web` part of the plan writes this sheet. Until then every slot is `none`.

## Detect

Stub.

## Commands

Stub.

## Tokens

| Token | Meaning | Fill from |
|---|---|---|
| `{{FORMAT_CASE}}` | Shell `case` pattern of the files the hook formats with Prettier, such as `*.ts\|*.tsx\|*.css` | the flavor table |
| `{{LINT_CASE}}` | Shell `case` pattern of the files the hook lints with ESLint | the flavor table |
| `{{FORMAT_GLOBS}}` | The same files as git pathspecs for `/open-pr`, such as `'*.ts' '*.tsx' '*.css'` | the flavor table |
| `{{LINT_GLOBS}}` | The linted files as git pathspecs | the flavor table |

## Files

| Source (in this folder) | Destination | When |
|---|---|---|
| `dot-claude/settings.json` | `.claude/settings.json` | projects with Prettier and ESLint installed |

## Test commands

Stub.

## MCP

Stub.

## After setup

Stub.

## Slots

### claude.pre-plan

none

### claude.conventions

none

### claude.quality

none

### open-pr.preflight

none

### open-pr.lint

none

### open-pr.build

none

### open-pr.test

none

### open-pr.localization

none

### open-pr.reviews

none

### open-pr.docs

none

### open-pr.verification

none

### release.version

none

### release.audit

none

### release.distribution

none
