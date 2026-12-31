#!/bin/bash
# Checks the kit's own contract. Run it before every commit: tools/check.sh
#
#   1. Inert names: nothing under template/, stacks/ or packs/ is named .claude or
#      CLAUDE.md, and nothing there is a symlink. Claude Code loads those names from
#      any subdirectory a session reads, so the kit stores them as dot-claude/ and
#      CLAUDE.template.md and SETUP.md maps them at copy time. The same goes for
#      global/: no CLAUDE.md or .claude anywhere under it (the config's CLAUDE.md is
#      global/CLAUDE.global.md, which tools/snapshot.sh and tools/restore.sh map).
#   2. Slots: every [kit: slot <id>] marker in template/ has a "### <id>" section in
#      every stacks/<stack>/STACK.md, and no sheet has a slot section the core lacks.
#   3. Tokens: every {{TOKEN}} is listed in SETUP.md or in the sheet's Tokens section.
#   4. JSON parses.
#   5. Hooks: each stack's PostToolUse command parses and, run with stub tools, leaves
#      foreign files alone, passes a clean file and exits 2 on a lint violation.
#   6. Every file in a stack folder is named in its sheet.
#   7. Shell and Python scripts parse, and so does every .mjs script when node is there.
#   8. Frontmatter: every top-level key in a SKILL.md, agent or rule file under template/,
#      stacks/ and global/ is one Claude Code reads (a key it ignores is a silent no-op).
#   9. Dead names: no hook matcher names MultiEdit, and global/settings.json has no
#      subagentStatusLine, no autoMode and no advisorModel.
#  10. Round trip: tools/restore.sh into an empty config folder, then tools/snapshot.sh
#      --check against it, finds no drift. It still finds none once the machine's "model" and
#      "modelSettings" differ there, and tools/restore.sh --replace keeps both.
#  11. Pipeline sections: every "## <name> (step N)" heading of template/dot-claude/
#      open-pr.md and release.md is named by the user-level skill that reads it.
#  12. Project checker: tools/check-project.sh (what an installed project must pass) fails on
#      the unfilled template copied into a temp repo, passes on a minimal filled project,
#      still passes when that project keeps its own release skill, and fails once it holds
#      .claude/skills/implement/.
#  13. Compaction: global/settings.json runs one PreCompact script of global/hooks, which exits 0
#      and prints 1 to 9,999 characters (exit 2 would block every compaction), and the state
#      script of /handoff reads the context size from a transcript and never fails.
#
# Needs jq and git, and rsync for check 10. Prints one line per failure and exits 1 when
# anything failed.

set -u
cd "$(dirname "$0")/.." || exit 1

GREP=/usr/bin/grep
TOKEN_RE='\{\{[A-Z][A-Z0-9_]*\}\}'
SLOT_RE='\[kit: slot [a-z][a-z.-]*\]'
SLOT_HEAD_RE='^### (claude|open-pr|release)\.'

fails=0
fail() {
  echo "FAIL: $*"
  fails=$((fails + 1))
}

command -v jq >/dev/null 2>&1 || {
  echo "FAIL: jq is not on PATH"
  exit 1
}

stacks=$(find stacks -mindepth 1 -maxdepth 1 -type d | sed 's|^stacks/||' | sort)
[ -n "$stacks" ] || fail "no stack folders under stacks/"

# --- 1. Inert names ---------------------------------------------------------

live=$(find template stacks packs \( -name .claude -o -name CLAUDE.md \) 2>/dev/null)
# shellcheck disable=SC2086
[ -z "$live" ] || fail "live-named paths in the payload (store them as dot-claude/ and CLAUDE.template.md):" $live
live=$(find global \( -name .claude -o -name CLAUDE.md \) 2>/dev/null)
# shellcheck disable=SC2086
[ -z "$live" ] || fail "live-named paths under global/ (the config's CLAUDE.md is stored as CLAUDE.global.md):" $live
links=$(find template stacks packs -type l 2>/dev/null)
# shellcheck disable=SC2086
[ -z "$links" ] || fail "symlinks in the payload:" $links

# --- 2. Slots ---------------------------------------------------------------

core_slots=$($GREP -rhoE "$SLOT_RE" template | sed 's/^\[kit: slot //; s/\]$//' | sort)
dup=$(echo "$core_slots" | uniq -d)
# shellcheck disable=SC2086
[ -z "$dup" ] || fail "slot marked twice in template/:" $dup
core_slots=$(echo "$core_slots" | uniq)
[ -n "$core_slots" ] || fail "no slot markers found in template/"

inline=$($GREP -rnE "$SLOT_RE" template | $GREP -vE ':[0-9]+:\[kit: slot [a-z][a-z.-]*\]$')
[ -z "$inline" ] || fail "a slot marker must stand alone on its line: $inline"

for s in $stacks; do
  sheet=stacks/$s/STACK.md
  if [ ! -f "$sheet" ]; then
    fail "$s: STACK.md is missing"
    continue
  fi
  for sec in "Detect" "Commands" "Tokens" "Files" "MCP" "After setup" "Slots"; do
    $GREP -qxF "## $sec" "$sheet" || fail "$s: STACK.md has no '## $sec' section"
  done
  sheet_slots=$($GREP -E "$SLOT_HEAD_RE" "$sheet" | sed 's/^### //' | sort)
  dup=$(echo "$sheet_slots" | uniq -d)
  # shellcheck disable=SC2086
  [ -z "$dup" ] || fail "$s: slot section appears twice:" $dup
  for id in $core_slots; do
    echo "$sheet_slots" | $GREP -qxF "$id" || fail "$s: STACK.md has no '### $id' section"
  done
  for id in $sheet_slots; do
    echo "$core_slots" | $GREP -qxF "$id" || fail "$s: '### $id' matches no slot marker in template/"
  done
  # A slot body runs to the next "## " or "### " heading and must not be empty.
  empty=$(awk '
    /^### (claude|open-pr|release)\./ { if (id != "" && !body) print id; id = substr($0, 5); body = 0; next }
    /^## / || /^### / { if (id != "" && !body) print id; id = ""; next }
    id != "" && $0 !~ /^[[:space:]]*$/ { body = 1 }
    END { if (id != "" && !body) print id }
  ' "$sheet")
  # shellcheck disable=SC2086
  [ -z "$empty" ] || fail "$s: slot section with no body (write none):" $empty
done

# --- 3. Tokens --------------------------------------------------------------

setup_tokens=$($GREP -oE "$TOKEN_RE" SETUP.md | sort -u)
for t in $($GREP -rhoE "$TOKEN_RE" template | sort -u); do
  echo "$setup_tokens" | $GREP -qxF "$t" || fail "template/ uses $t, which SETUP.md does not list"
done
for s in $stacks; do
  sheet=stacks/$s/STACK.md
  [ -f "$sheet" ] || continue
  sheet_tokens=$(awk '/^## Tokens$/ { f = 1; next } /^## / { f = 0 } f' "$sheet" | $GREP -oE "$TOKEN_RE" | sort -u)
  for t in $($GREP -rhoE "$TOKEN_RE" "stacks/$s" | sort -u); do
    echo "$setup_tokens" | $GREP -qxF "$t" && continue
    echo "$sheet_tokens" | $GREP -qxF "$t" && continue
    fail "$s: $t is listed neither in SETUP.md nor in the sheet's Tokens section"
  done
done

# --- 4. JSON ----------------------------------------------------------------

for j in $(find template stacks packs global -name '*.json' | sort); do
  jq empty "$j" 2>/dev/null || fail "$j does not parse as JSON"
done

# --- 5. Hooks ---------------------------------------------------------------

# A file each stack's hook must act on, relative to the project root.
sample_for() {
  case $1 in
    ios) echo "Sources/App/Thing.swift" ;;
    web) echo "src/app/page.ts" ;;
    backend) echo "supabase/functions/hello/index.ts" ;;
    android) echo "app/src/main/java/com/example/Thing.kt" ;;
    *) echo "" ;;
  esac
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
stub=$tmp/bin
proj=$tmp/Proj
bare=$tmp/Bare
mkdir -p "$stub" "$tmp/jqonly" "$proj/node_modules/.bin" "$bare"
ln -s "$(command -v jq)" "$stub/jq"
ln -s "$(command -v jq)" "$tmp/jqonly/jq"

# Formatters always pass. Linters fail when STUB_FAIL=1.
write_stub() {
  printf '#!/bin/sh\n%s\n' "$2" >"$1"
  chmod +x "$1"
}
lint_stub='[ "${STUB_FAIL:-0}" = 1 ] && { echo "stub violation"; exit 1; }; exit 0'
write_stub "$stub/swiftformat" 'exit 0'
write_stub "$stub/swiftlint" "$lint_stub"
write_stub "$stub/ktlint" "$lint_stub"
write_stub "$stub/deno" 'case "$1" in lint) [ "${STUB_FAIL:-0}" = 1 ] && { echo "stub violation" >&2; exit 1; } ;; esac; exit 0'
write_stub "$proj/node_modules/.bin/prettier" 'exit 0'
write_stub "$proj/node_modules/.bin/eslint" "$lint_stub"

path_stub="$stub:/usr/bin:/bin"
path_none="$tmp/jqonly:/usr/bin:/bin"

# run_hook <command> <project dir> <file path> <STUB_FAIL> <PATH>: prints the exit status.
run_hook() {
  printf '{"tool_input":{"file_path":"%s"}}' "$3" |
    CLAUDE_PROJECT_DIR="$2" STUB_FAIL="$4" PATH="$5" sh -c "$1" >/dev/null 2>&1
  echo $?
}
expect() {
  [ "$2" = "$3" ] || fail "$1: exit $3, expected $2"
}

for s in $stacks; do
  settings=stacks/$s/dot-claude/settings.json
  [ -f "$settings" ] || continue
  count=$(jq '[.hooks.PostToolUse[]?.hooks[]? | select(.type == "command")] | length' "$settings" 2>/dev/null)
  if [ "$count" != 1 ]; then
    fail "$s: settings.json holds $count PostToolUse commands, and this check tests exactly one per stack"
    continue
  fi
  sample=$(sample_for "$s")
  if [ -z "$sample" ]; then
    fail "$s: add a sample file for this stack to sample_for() in tools/check.sh"
    continue
  fi
  cmd=$(jq -r '.hooks.PostToolUse[].hooks[] | select(.type == "command") | .command' "$settings" |
    sed -e 's#{{FORMAT_CASE}}#*.ts|*.tsx|*.css#g' -e 's#{{LINT_CASE}}#*.ts|*.tsx#g' -e 's#{{CONTRACTS_DIR}}#docs/api-contracts#g')
  case $cmd in
    *'{{'*)
      fail "$s: the hook holds a token this check has no sample value for"
      continue
      ;;
  esac
  if ! sh -n -c "$cmd" 2>/dev/null; then
    fail "$s: the hook command does not parse under sh"
    continue
  fi
  upper=$(printf '%s' "$proj" | tr '[:lower:]' '[:upper:]')
  expect "$s hook, file outside the repo" 0 "$(run_hook "$cmd" "$proj" "/elsewhere/$sample" 1 "$path_stub")"
  expect "$s hook, file of another type" 0 "$(run_hook "$cmd" "$proj" "$proj/notes/readme.txt" 1 "$path_stub")"
  expect "$s hook, clean file" 0 "$(run_hook "$cmd" "$proj" "$proj/$sample" 0 "$path_stub")"
  expect "$s hook, lint violation" 2 "$(run_hook "$cmd" "$proj" "$proj/$sample" 1 "$path_stub")"
  expect "$s hook, same path in another letter case" 2 "$(run_hook "$cmd" "$proj" "$upper/$sample" 1 "$path_stub")"
  expect "$s hook, tools not installed" 0 "$(run_hook "$cmd" "$bare" "$bare/$sample" 1 "$path_none")"
done

# --- 6. Stack files are named in their sheet --------------------------------

for s in $stacks; do
  sheet=stacks/$s/STACK.md
  [ -f "$sheet" ] || continue
  for f in $(find "stacks/$s" -type f ! -name STACK.md ! -name .DS_Store | sed "s|^stacks/$s/||" | sort); do
    named=0
    $GREP -qF "$f" "$sheet" && named=1
    # A folder two or more levels deep, such as dot-claude/rules/, names every file in it.
    d=$(dirname "$f")
    while [ "$named" = 0 ]; do
      case $d in
        */*) ;;
        *) break ;;
      esac
      $GREP -qF "$d/" "$sheet" && named=1
      d=$(dirname "$d")
    done
    [ "$named" = 1 ] || fail "$s: $f is not named in STACK.md"
  done
done

# --- 7. Scripts parse -------------------------------------------------------

for f in template/scripts/*.sh global/hooks/*.sh tools/*.sh $(find stacks -name '*.sh') $(find global/skills -name '*.sh'); do
  [ -f "$f" ] || continue
  bash -n "$f" 2>/dev/null || fail "$f: bash -n reports a syntax error"
done
if command -v python3 >/dev/null 2>&1; then
  for f in tools/*.py $(find template stacks -name '*.py'); do
    [ -f "$f" ] || continue
    python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$f" 2>/dev/null || fail "$f: does not parse as Python"
  done
fi
if command -v node >/dev/null 2>&1; then
  for f in $(find template stacks packs global tools -name '*.mjs' | sort); do
    node --check "$f" 2>/dev/null || fail "$f: node --check reports a syntax error"
  done
fi

# --- 8. Frontmatter ---------------------------------------------------------

skill_keys='name description when_to_use argument-hint arguments disable-model-invocation user-invocable allowed-tools disallowed-tools model effort context agent background hooks paths shell metadata license compatibility'
agent_keys='name description tools disallowedTools model permissionMode maxTurns autoCompactWindow skills mcpServers hooks memory background omitClaudeMd effort isolation color initialPrompt experimental'
rule_keys='paths'

# bad_keys <file> <allowed keys>: prints each top-level frontmatter key not in the list.
bad_keys() {
  awk -v allowed="$2" '
    BEGIN { n = split(allowed, a, " "); for (i = 1; i <= n; i++) ok[a[i]] = 1 }
    { sub(/\r$/, "") }
    NR == 1 { if ($0 != "---") exit; infm = 1; next }
    infm && $0 == "---" { exit }
    infm && /^[A-Za-z_][A-Za-z0-9_-]*:/ { k = $0; sub(/:.*/, "", k); if (!(k in ok)) print k }
  ' "$1"
}

# check_keys <kind> <allowed keys> <file>...
check_keys() {
  kind=$1
  allowed=$2
  shift 2
  for f in "$@"; do
    for k in $(bad_keys "$f" "$allowed"); do
      fail "$f: frontmatter key '$k' is not one Claude Code reads in $kind files"
    done
  done
}

# shellcheck disable=SC2046
check_keys skill "$skill_keys" $(find template stacks global -name SKILL.md | sort)
# shellcheck disable=SC2046
check_keys agent "$agent_keys" $(find template stacks global -path '*/agents/*.md' | sort)
# shellcheck disable=SC2046
check_keys rule "$rule_keys" $(find template stacks global -path '*/rules/*.md' | sort)

# --- 9. Dead names ----------------------------------------------------------

for j in $(find template stacks global -name '*.json' | sort); do
  if jq -e '[.. | objects | select(has("matcher")) | .matcher | select(type == "string" and contains("MultiEdit"))] | length > 0' "$j" >/dev/null 2>&1; then
    fail "$j: a hook matcher names MultiEdit, a tool that no longer exists (use Edit|Write)"
  fi
done
$GREP -qE '"[A-Za-z|]*MultiEdit[A-Za-z|]*"' SETUP.md && fail "SETUP.md has a quoted matcher naming MultiEdit: its jq filter must match the hooks' matcher, Edit|Write"
if [ -f global/settings.json ]; then
  for k in subagentStatusLine autoMode advisorModel; do
    if jq -e --arg k "$k" 'has($k)' global/settings.json >/dev/null 2>&1; then
      fail "global/settings.json has $k, which does not belong in the snapshot (subagentStatusLine is gone, autoMode is machine-local, the advisor is gone)"
    fi
  done
else
  fail "global/settings.json is missing"
fi

# --- 10. Round trip ---------------------------------------------------------

if command -v rsync >/dev/null 2>&1; then
  trip=$tmp/roundtrip
  mkdir -p "$trip"
  # $tmp stands in for the Touch Bar app, so the settings are restored unfiltered.
  restore_trip() {
    CLAUDE_CONFIG_DIR="$trip" CLAUDE_KIT_TOUCHBAR_APP="$tmp" bash tools/restore.sh "$@" >"$tmp/restore.out" 2>&1
  }
  # no_drift <what was done>
  no_drift() {
    out=$(CLAUDE_CONFIG_DIR="$trip" bash tools/snapshot.sh --check 2>&1)
    [ "$out" = "no drift" ] || fail "$1, tools/snapshot.sh --check does not print 'no drift': $(echo "$out" | tr '\n' ' ')"
  }
  # edit_trip <jq filter>: changes the settings the machine has.
  edit_trip() {
    jq --argjson machine "$machine" "$1" "$trip/settings.json" >"$tmp/settings.json" &&
      cp "$tmp/settings.json" "$trip/settings.json"
  }
  if restore_trip; then
    no_drift "after tools/restore.sh"
    machine='{"model":"kit-check-model","modelSettings":{"kit-check-model":{"effortLevel":"low"}}}'
    edit_trip '. + $machine'
    no_drift "with the machine's own model and modelSettings"
    # One more difference, so that --replace has a reason to write the file.
    edit_trip '.kitCheck = true'
    if ! restore_trip --replace; then
      fail "tools/restore.sh --replace failed: $(tail -n 3 "$tmp/restore.out" | tr '\n' ' ')"
    elif ! jq -e --argjson machine "$machine" '.model == $machine.model and .modelSettings == $machine.modelSettings and (has("kitCheck") | not)' "$trip/settings.json" >/dev/null; then
      fail "tools/restore.sh --replace does not keep the machine's model and modelSettings, or did not replace settings.json"
    fi
  else
    fail "tools/restore.sh into an empty config folder failed: $(tail -n 3 "$tmp/restore.out" | tr '\n' ' ')"
  fi
else
  fail "rsync is not on PATH, and tools/snapshot.sh needs it"
fi

# --- 11. Pipeline sections --------------------------------------------------

# The user-level skill finds a step's project text by its section name, so a heading
# renamed on one side only would make the skill skip that step without a word.
for p in open-pr release; do
  tpl=template/dot-claude/$p.md
  skill=global/skills/$p/SKILL.md
  if [ ! -f "$tpl" ] || [ ! -f "$skill" ]; then
    fail "$p: $tpl or $skill is missing"
    continue
  fi
  $GREP -E '^## .+ \(step [0-9]+[a-z]?\)$' "$tpl" | sed 's/^## //' >"$tmp/sections"
  [ -s "$tmp/sections" ] || fail "$tpl has no '## <name> (step N)' section"
  while IFS= read -r sec; do
    $GREP -qF "\`$sec\`" "$skill" || fail "$skill never names the section '$sec' of $tpl"
  done <"$tmp/sections"
done

# --- 12. Project checker ----------------------------------------------------

# tools/check-project.sh is what every installed project must pass (SETUP.md step 7). It must
# reject the unfilled template, accept a minimal filled project and reject that project again
# once it holds a copy of a user-level skill.

# new_project <dir>: a git repo on main with an empty .claude/ folder and one commit.
new_project() {
  mkdir -p "$1/.claude"
  git -C "$1" init -q
  git -C "$1" symbolic-ref HEAD refs/heads/main
  git -C "$1" -c user.name=kit -c user.email=kit@example.invalid -c commit.gpgsign=false commit -q --allow-empty -m fixture
}

pdir=$tmp/unfilled
new_project "$pdir"
cp template/CLAUDE.template.md "$pdir/CLAUDE.md"
cp template/dot-claude/open-pr.md "$pdir/.claude/open-pr.md"
if tools/check-project.sh "$pdir" >"$tmp/project.out" 2>&1; then
  fail "tools/check-project.sh passes on the unfilled template: it must reject it"
elif ! $GREP -q '^FAIL: ' "$tmp/project.out"; then
  fail "tools/check-project.sh exits 1 on the unfilled template with no FAIL line: $(tr '\n' ' ' <"$tmp/project.out")"
fi

pdir=$tmp/filled
new_project "$pdir"
printf '%s\n' '# CLAUDE.md: Demo' '' '## How to work' '- **PRs target `main`**: always use `gh pr create --base main`' >"$pdir/CLAUDE.md"
printf '%s\n' '# /open-pr steps for this project' '' '## Lint (step 2)' '' 'Run the linter on the changed files.' >"$pdir/.claude/open-pr.md"
if ! tools/check-project.sh "$pdir" >"$tmp/project.out" 2>&1 || [ "$(tail -n 1 "$tmp/project.out")" != "project checks passed" ]; then
  fail "tools/check-project.sh rejects a minimal filled project: $(tr '\n' ' ' <"$tmp/project.out")"
fi

# A project may keep its own release skill: with no .claude/release.md the user-level skill
# follows it, so the checker must accept it.
mkdir -p "$pdir/.claude/skills/release"
printf '%s\n' '---' 'name: release' '---' >"$pdir/.claude/skills/release/SKILL.md"
if ! tools/check-project.sh "$pdir" >"$tmp/project.out" 2>&1 || [ "$(tail -n 1 "$tmp/project.out")" != "project checks passed" ]; then
  fail "tools/check-project.sh rejects a project that keeps its own release skill and has no .claude/release.md: $(tr '\n' ' ' <"$tmp/project.out")"
fi

mkdir -p "$pdir/.claude/skills/implement"
printf '%s\n' '---' 'name: implement' '---' >"$pdir/.claude/skills/implement/SKILL.md"
if tools/check-project.sh "$pdir" >"$tmp/project.out" 2>&1; then
  fail "tools/check-project.sh passes on a project with .claude/skills/implement: it must reject it"
elif ! $GREP -q '^FAIL: \.claude/skills/implement' "$tmp/project.out"; then
  fail "tools/check-project.sh rejects that project without naming .claude/skills/implement: $(tr '\n' ' ' <"$tmp/project.out")"
fi

# --- 13. Compaction ---------------------------------------------------------

# Claude Code takes what the PreCompact hook prints as instructions for the summary, cuts it at
# 10,000 characters, and reads exit 2 as "do not compact".
cmd=$(jq -r '[.hooks.PreCompact[]?.hooks[]?.command] | if length == 1 then .[0] else "" end' global/settings.json 2>/dev/null)
f=global/hooks/${cmd##*/}
# shellcheck disable=SC2088
if [ "$cmd" != "~/.claude/hooks/${cmd##*/}" ] || [ ! -x "$f" ]; then
  fail "global/settings.json must run one PreCompact command, an executable script of global/hooks (found '$cmd')"
else
  out=$(echo '{"hook_event_name":"PreCompact","trigger":"manual"}' | "$f" 2>&1)
  expect "$f" 0 "$?"
  { [ "${#out}" -gt 0 ] && [ "${#out}" -lt 10000 ]; } || fail "$f prints ${#out} characters, and must print 1 to 9,999"
fi

# /handoff runs this script while it loads, where a failing command would stop the skill.
state=global/skills/handoff/state.sh
scfg=$tmp/statecfg
log=$scfg/projects/demo/s1.jsonl
mkdir -p "$scfg/projects/demo" "$scfg/plans"
[ -x "$state" ] || fail "$state is missing or not executable"
# Auto and plan mode pass over the settings' Bash(*), and /handoff then stops in plan mode.
$GREP -qxF 'allowed-tools: Bash("${CLAUDE_SKILL_DIR}/state.sh" *)' global/skills/handoff/SKILL.md ||
  fail "global/skills/handoff/SKILL.md does not allow its own state.sh in allowed-tools"
# expect_state <case> <first line expected>
expect_state() {
  out=$(CLAUDE_CONFIG_DIR="$scfg" "$state" s1 2>&1)
  expect "$state, $1" 0 "$?"
  first=$(echo "$out" | head -n 1)
  [ "$first" = "$2" ] || fail "$state, $1: prints '$first', expected '$2'"
}
expect_state "no transcript" "Context: unknown (/context shows it)"
{
  echo '{"type":"assistant","message":{"usage":{"input_tokens":5,"output_tokens":5}}}'
  echo 'a line that does not parse'
  echo '{"type":"assistant","message":{"usage":{"input_tokens":10,"cache_read_input_tokens":411000,"cache_creation_input_tokens":900,"output_tokens":90}}}'
  echo '{"type":"assistant","isSidechain":true,"message":{"usage":{"input_tokens":7000}}}'
  echo '{"type":"user","message":{"content":"next"}}'
} >"$log"
expect_state "the last answer" "Context: about 412k tokens"
echo '{"type":"system","subtype":"compact_boundary"}' >>"$log"
expect_state "after a compaction" "Context: just compacted, no answer since"
# The plan of the checked-out branch, and not the one of a branch whose name only starts the same.
new_project "$tmp/staterepo"
git -C "$tmp/staterepo" checkout -q -b feature/demo
echo 'Branch: feature/demo' >"$scfg/plans/right.md"
echo 'Branch: feature/demo-two' >"$scfg/plans/wrong.md"
out=$(kit=$PWD && cd "$tmp/staterepo" && CLAUDE_CONFIG_DIR="$scfg" "$kit/$state" s1 2>&1 | $GREP '^Plan of this branch: ')
[ "$out" = "Plan of this branch: $scfg/plans/right.md" ] || fail "$state: names the plan of the checked-out branch as '$out'"

if [ "$fails" -gt 0 ]; then
  echo "$fails check(s) failed"
  exit 1
fi
echo "all checks passed"
