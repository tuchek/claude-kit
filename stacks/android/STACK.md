# Stack: Android

Stub from the skeleton commit: the `android` part of the plan writes this sheet. Until then every slot is `none`.

## Detect

Stub.

## Commands

Stub.

## Tokens

None beyond SETUP's table.

## Files

| Source (in this folder) | Destination | When |
|---|---|---|
| `dot-claude/settings.json` | `.claude/settings.json` | always |

## Test commands

Stub.

## MCP

Stub.

## After setup

Hook checked with ktlint 1.8.0 (Homebrew) on 2026-12-04: `ktlint -F <absolute path>` rewrites the file in place and exits 0 when nothing is left, exits 1 when a violation cannot be corrected and prints it on stdout with "(cannot be auto-corrected)"; it reads the `.editorconfig` above the file whatever the working directory; `--relative` prints paths relative to the working directory; `.kts` files take the same command; one call takes about half a second. Without `ktlint_function_naming_ignore_when_annotated_with = Composable` in `.editorconfig` every PascalCase `@Composable` function fails `standard:function-naming`. The formatter restructures code, not only whitespace: a block body holding one `return` became an expression body.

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
