#!/bin/bash
# Cold install test: does SETUP.md work for an installer that has only SETUP.md and a repo?
#
#   tools/cold-install.sh <ios|web|backend|android>
#
# Builds a scratch git repo with the smallest fixture the stack's sheet detects (ios: a SwiftPM
# package; web: the static flavor; backend: a Supabase folder; android: a Gradle project), on main
# plus development (backend: main only), and runs `claude -p` in it with a prompt that says to
# follow SETUP.md, gives the answers SETUP would ask a user for and forbids system and plugin
# installs. Then it checks the result without trusting the reply: the install commit exists, the
# files of the project layout exist, SETUP step 7's greps print nothing, the JSON parses, no
# symlink is broken and the tree is clean. It prints each check, the reply's "## Guesses"
# section, the cost and the scratch path, and exits 1 when a check failed.
#
# COLD_INSTALL_ARGS adds flags to claude, split on whitespace (no quoted values), e.g.
# COLD_INSTALL_ARGS="--permission-mode acceptEdits" when the user's settings do not already let
# claude run shell commands headless. A real run is billed, up to --max-budget-usd 5. The greps
# below are copied from SETUP.md step 7 (check 2): change both together.
#
# Only total_cost_usd is a confirmed field of claude's JSON result. The others are read
# defensively and print as "unknown" when absent.

set -euo pipefail

KIT=$(cd "$(dirname "$0")/.." && pwd -P)
INSTALL_COMMIT='chore: add claude setup from claude-kit'

usage() {
  echo "usage: tools/cold-install.sh <ios|web|backend|android>" >&2
  exit 2
}

die() {
  echo "cold-install: $1" >&2
  exit 2
}

[ "$#" -eq 1 ] || usage
stack=$1
case $stack in
  ios | web | backend | android) ;;
  *) usage ;;
esac

command -v claude >/dev/null || die "claude is not on PATH"
command -v jq >/dev/null || die "jq is not on PATH"
command -v git >/dev/null || die "git is not on PATH"

scratch=$(mktemp -d)
repo=$scratch/repo
mkdir -p "$repo"

# --- Fixtures ---------------------------------------------------------------

# put <path> <text>: writes a fixture file, creating its folder.
put() {
  mkdir -p "$(dirname "$repo/$1")"
  printf '%s\n' "$2" >"$repo/$1"
}

dev=1
case $stack in
  ios)
    put Package.swift '// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Demo",
    targets: [
        .target(name: "Demo"),
        .testTarget(name: "DemoTests", dependencies: ["Demo"]),
    ]
)'
    put Sources/Demo/Demo.swift 'public struct Demo {
    public init() {}
}'
    put Tests/DemoTests/DemoTests.swift 'import Testing
@testable import Demo

@Test func createsDemo() {
    _ = Demo()
}'
    answers='This is a SwiftPM package: no Xcode project, no String Catalog, no Supabase.'
    ;;
  web)
    put index.html '<!doctype html>
<html lang="en">
  <head><meta charset="utf-8"><title>Demo</title></head>
  <body><h1>Demo</h1></body>
</html>'
    answers='This is a static site (index.html, no package.json, no Supabase). The host is GitHub Pages and the production URL is https://demo.example.com.'
    ;;
  backend)
    dev=0
    put supabase/config.toml 'project_id = "demo"'
    put supabase/migrations/20250101000000_init.sql 'create table if not exists public.notes (
  id uuid primary key default gen_random_uuid()
);'
    put supabase/functions/hello/index.ts 'Deno.serve(() => new Response("ok"));'
    answers='The Supabase project ref is abcdefghijklmnopqrst. The repo keeps no shared API contract types, and no client repo calls this backend. Do not create a development branch: main is the integration branch.'
    ;;
  android)
    put settings.gradle.kts 'rootProject.name = "Demo"
include(":app")'
    put app/build.gradle.kts 'plugins {
    id("com.android.application")
}'
    put app/src/main/AndroidManifest.xml '<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application />
</manifest>'
    put app/src/main/java/com/example/demo/MainActivity.kt 'package com.example.demo

class MainActivity'
    answers='This is a standard single-module app with Compose UI and no Supabase.'
    ;;
esac
put README.md "# Demo

A scratch project for a cold install test."

git -C "$repo" init -q
git -C "$repo" symbolic-ref HEAD refs/heads/main
git -C "$repo" config user.name "Cold Install"
git -C "$repo" config user.email "cold-install@example.invalid"
git -C "$repo" add -A
git -C "$repo" commit -q -m "chore: fixture"
integ=main
if [ "$dev" = 1 ]; then
  git -C "$repo" branch development
  integ=development
fi

# --- The run ----------------------------------------------------------------

prompt="Set up this project from the claude-kit checkout at $KIT: read $KIT/SETUP.md and follow it. You are in the project's root. Nobody is available to answer questions, so these are the answers SETUP.md would ask the user for.

- The project is called ColdDemo. Its shared TODO is TODO.md in the repo root, in a section called Demo.
- There is no companion backend repo, no memory/ folder and no CI.
- $answers

Rules for this run:
- Install nothing on this machine: no brew, no npm install -g, no pip, no plugin install (claude plugin ... or /plugin ...). Name what you would have installed in your final reply instead. Tools already on PATH are fine to use.
- Do not push. Change nothing outside this repo; the kit checkout is read-only.
- Where SETUP.md or the sheet leaves you to guess, take the most reasonable reading and carry on.

End your final reply with a section headed '## Guesses': every place where the instructions were ambiguous, missing or wrong, and what you did there. Write 'none' under it if there was none."
printf '%s\n' "$prompt" >"$scratch/prompt.txt"

extra=()
read -r -a extra <<<"${COLD_INSTALL_ARGS:-}"

echo "cold-install: $stack in $repo"
cd "$repo"
code=0
claude -p "$prompt" --model sonnet --add-dir "$KIT" --max-budget-usd 5 --output-format json \
  ${extra[@]+"${extra[@]}"} </dev/null >"$scratch/result.json" 2>"$scratch/stderr.log" || code=$?

# --- The result, read defensively -------------------------------------------

json_ok=0
if jq -e . "$scratch/result.json" >/dev/null 2>&1; then
  json_ok=1
  # A JSON array (a stream) holds the result as its last "result" object.
  jq 'if type == "array" then (map(select(type == "object" and .type == "result")) | last // {}) else . end' \
    "$scratch/result.json" >"$scratch/result.obj.json"
  jq -r '(.result // .response // .text // "") | if type == "string" then . else tostring end' \
    "$scratch/result.obj.json" >"$scratch/reply.md"
  cost=$(jq -r '.total_cost_usd // "unknown"' "$scratch/result.obj.json")
  subtype=$(jq -r '.subtype // "unknown"' "$scratch/result.obj.json")
  turns=$(jq -r '.num_turns // "unknown"' "$scratch/result.obj.json")
else
  : >"$scratch/reply.md"
  cost=unknown
  subtype=unknown
  turns=unknown
fi

# --- Checks, independent of the reply ---------------------------------------

fails=0
pass() {
  echo "PASS: $1"
}
bad() {
  echo "FAIL: $1"
  fails=$((fails + 1))
}

if [ "$json_ok" = 1 ]; then
  pass "claude's output parses as JSON"
else
  bad "claude's output does not parse as JSON (exit $code; see $scratch/result.json and stderr.log)"
fi

subjects=$(git log "$integ" --format=%s 2>/dev/null || true)
if grep -qxF "$INSTALL_COMMIT" <<<"$subjects"; then
  pass "the install commit is on $integ"
else
  bad "no '$INSTALL_COMMIT' commit on $integ"
fi

# The project layout: always CLAUDE.md and .claude/open-pr.md; the rest follows the sheets.
require="CLAUDE.md .claude/open-pr.md"
absent=".claude/skills/open-pr .claude/skills/release .claude/skills/show-todo"
rules=0
case $stack in
  ios | android)
    require="$require .claude/test-commands .claude/settings.json"
    rules=1
    ;;
  web)
    require="$require .claude/test-commands"
    absent="$absent .claude/settings.json"
    ;;
  backend)
    require="$require .claude/settings.json .claude/skills/new-migration/SKILL.md"
    absent="$absent .claude/test-commands"
    rules=1
    ;;
esac
if [ "$dev" = 1 ]; then
  require="$require .claude/release.md"
else
  absent="$absent .claude/release.md"
fi
missing=""
for f in $require; do
  [ -f "$f" ] || missing="$missing $f"
done
if [ "$rules" = 1 ] && ! ls .claude/rules/*.md >/dev/null 2>&1; then
  missing="$missing .claude/rules/*.md"
fi
present=""
for f in $absent; do
  [ ! -e "$f" ] || present="$present $f"
done
if [ -z "$missing" ] && [ -z "$present" ]; then
  pass "the project layout is in place"
else
  [ -z "$missing" ] || bad "missing:$missing"
  [ -z "$present" ] || bad "present, though this layout has none:$present"
fi

# SETUP.md step 7, check 2, copied exactly. Each must print nothing.
tokens=$(/usr/bin/grep -rnE --exclude-dir=worktrees '\{\{[A-Z][A-Z0-9_]*\}\}' CLAUDE.md .claude .mcp.json agent_docs scripts/setup-memory-symlink.sh scripts/translate.py 2>/dev/null || true)
markers=$(/usr/bin/grep -rn --exclude-dir=worktrees -F '[kit:' CLAUDE.md .claude .mcp.json agent_docs scripts/setup-memory-symlink.sh scripts/translate.py 2>/dev/null || true)
nones=$(/usr/bin/grep -rnx 'none' CLAUDE.md .claude/open-pr.md .claude/release.md .claude/skills 2>/dev/null || true)
if [ -z "$tokens" ]; then pass "no {{TOKEN}} left"; else bad "tokens left:
$tokens"; fi
if [ -z "$markers" ]; then pass "no [kit:] marker left"; else bad "markers left:
$markers"; fi
if [ -z "$nones" ]; then pass "no stray 'none' left"; else bad "stray none:
$nones"; fi

# SETUP.md step 7, check 3: the JSON files that exist parse.
json_bad=""
for f in .claude/settings.json .mcp.json; do
  [ ! -f "$f" ] || jq empty "$f" 2>/dev/null || json_bad="$json_bad $f"
done
if [ -z "$json_bad" ]; then pass "the JSON files parse"; else bad "does not parse:$json_bad"; fi

# SETUP.md step 7, check 1: every symlink resolves.
broken=$(find -L .claude/skills -type l 2>/dev/null || true)
if [ -z "$broken" ]; then pass "no broken symlink"; else bad "broken symlinks:
$broken"; fi

dirty=$(git status --porcelain)
if [ -z "$dirty" ]; then pass "the tree is clean"; else bad "the tree is not clean:
$dirty"; fi

# --- Report -----------------------------------------------------------------

echo
echo "claude exit $code, subtype $subtype, turns $turns"
echo
echo "Guesses:"
guesses=$(awk '/^#+ +Guesses/ { f = 1; next } f && /^#+ / { exit } f' "$scratch/reply.md")
if [ -n "$guesses" ]; then
  printf '%s\n' "$guesses"
else
  echo "(no Guesses section in the reply; its last lines follow)"
  tail -n 15 "$scratch/reply.md"
fi
echo
echo "total_cost_usd: $cost"
echo "scratch: $scratch (repo, prompt.txt, result.json, reply.md, stderr.log)"

if [ "$fails" -gt 0 ]; then
  echo "$fails check(s) failed"
  exit 1
fi
echo "all checks passed"
