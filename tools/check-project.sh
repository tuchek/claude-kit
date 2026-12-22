#!/bin/bash
# Checks an installed project against the kit's contract (tools/check.sh checks the kit itself).
# Run it from the project's root, or pass the root: tools/check-project.sh [<project root>]
#
# The kit is this script's own checkout. The project is only read: temp files go to a mktemp
# folder that is removed on exit. Needs jq and git.
#
#   1. The folder is a git work tree. CLAUDE.md holds a "PRs target `<branch>`" line, and that
#      branch exists locally or on origin: the user-level skills stop without it.
#   2. Pipeline: .claude/open-pr.md exists. With no such file, a project that has its own
#      .claude/skills/open-pr/SKILL.md keeps it (a NOTE: the user-level skill follows it, and
#      checks 3 and 4 leave open-pr out); with neither, that is a failure. The same holds for
#      /release alone: with no .claude/release.md, a project's own .claude/skills/release/SKILL.md
#      is the release flow the user-level skill follows (a NOTE, and check 3 leaves release out).
#   3. No .claude/skills/<name> for a name in the kit's global/skills/: the user-level skill of
#      the same name wins, so the project's copy never runs.
#   4. Every "## " heading of .claude/open-pr.md and .claude/release.md has the form
#      "## <name> (step N)" and is named by the kit's open-pr or release skill. A heading the
#      skill does not name is a step that never runs.
#   5. SETUP.md step 7's commands: no {{TOKEN}}, no [kit: marker and no stray "none" left,
#      .claude/settings.json and .mcp.json parse, no broken symlink under .claude/skills.
#   6. .claude/settings.json has no hook matcher that names MultiEdit, a tool that no longer exists.
#   7. .claude/rules/*.md: a frontmatter key other than paths fails. A paths pattern that
#      matches no file of the project is a WARN: the rule never loads, which in a new project
#      can be right. git reads the patterns, so its glob rules apply (braces are expanded here).
#   8. .claude/test-commands is a NOTE: nothing reads it any more.
#
# Prints FAIL: lines (counted), WARN: lines (never a failure) and NOTE: lines, then "project
# checks passed", or "<n> check(s) failed" and exit 1.

set -u

KIT=$(cd "$(dirname "$0")/.." && pwd -P) || exit 1
GREP=/usr/bin/grep

fails=0
fail() {
  echo "FAIL: $*"
  fails=$((fails + 1))
}
warn() {
  echo "WARN: $*"
}
note() {
  echo "NOTE: $*"
}

# fail_hits <message> <lines>: one FAIL line, then the lines indented, at most ten of them.
fail_hits() {
  fail "$1"
  printf '%s\n' "$2" | head -n 10 | sed 's/^/  /'
  total=$(printf '%s\n' "$2" | wc -l | tr -d ' ')
  [ "$total" -le 10 ] || echo "  ... and $((total - 10)) more"
}

[ "$#" -le 1 ] || {
  echo "usage: tools/check-project.sh [<project root>]" >&2
  exit 2
}
command -v jq >/dev/null 2>&1 || {
  echo "FAIL: jq is not on PATH"
  exit 1
}
command -v git >/dev/null 2>&1 || {
  echo "FAIL: git is not on PATH"
  exit 1
}
[ -d "$KIT/global/skills" ] || {
  echo "FAIL: $KIT/global/skills is missing: this script must sit in the kit's tools/ folder"
  exit 1
}

root=${1:-.}
cd "$root" 2>/dev/null || {
  echo "FAIL: $root is not a folder"
  exit 1
}

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT

# --- 1. Git work tree and the integration branch ----------------------------

in_git=0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && in_git=1
[ "$in_git" = 1 ] || fail "$PWD is not a git work tree"

if [ ! -f CLAUDE.md ]; then
  fail "CLAUDE.md is missing"
else
  target=$(tr -d '\r' <CLAUDE.md | sed -n 's/.*PRs target `\([^`]*\)`.*/\1/p' | head -n 1)
  if [ -z "$target" ]; then
    fail "CLAUDE.md has no \"PRs target \`<branch>\`\" line, and the user-level skills stop without it"
  elif [ "$in_git" = 1 ] && ! git show-ref --verify --quiet "refs/heads/$target" && ! git show-ref --verify --quiet "refs/remotes/origin/$target"; then
    fail "CLAUDE.md says PRs target \`$target\`, a branch that exists neither locally nor on origin"
  fi
fi

# --- 2. Pipeline ------------------------------------------------------------

own=0
if [ -f .claude/open-pr.md ]; then
  :
elif [ -f .claude/skills/open-pr/SKILL.md ]; then
  own=1
  note "this project keeps its own /open-pr (.claude/skills/open-pr/SKILL.md), which the user-level skill follows"
else
  fail "neither .claude/open-pr.md nor .claude/skills/open-pr/SKILL.md exists, so /open-pr has no project steps to read"
fi

# /release is found the same way: with no .claude/release.md, the project's own release skill is
# the whole release flow (a release with no PR to main and no tag, for one).
own_release=0
if [ ! -f .claude/release.md ] && [ -f .claude/skills/release/SKILL.md ]; then
  own_release=1
  note "this project keeps its own /release (.claude/skills/release/SKILL.md), which the user-level skill follows"
fi

# --- 3. No project copy of a user-level skill -------------------------------

for d in "$KIT"/global/skills/*/; do
  [ -d "$d" ] || continue
  n=$(basename "$d")
  case $n in
    open-pr) [ "$own" = 0 ] || continue ;;
    release) [ "$own_release" = 0 ] || continue ;;
  esac
  if [ -e ".claude/skills/$n" ] || [ -L ".claude/skills/$n" ]; then
    fail ".claude/skills/$n: the user-level skill of the same name wins, so this project copy never runs"
  fi
done

# --- 4. Pipeline sections ---------------------------------------------------

# The user-level skill finds a step's project text by its section name, so a heading it does
# not name is a step that never runs (the same rule as check 11 of tools/check.sh).
if [ "$own" = 0 ]; then
  for p in open-pr release; do
    f=.claude/$p.md
    [ -f "$f" ] || continue
    skill=$KIT/global/skills/$p/SKILL.md
    if [ ! -f "$skill" ]; then
      fail "$skill is missing"
      continue
    fi
    # The "## " headings outside fenced code blocks.
    awk '
      { sub(/\r$/, "") }
      /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
      !fence && /^## / { sub(/[[:space:]]+$/, ""); print }
    ' "$f" >"$tmp/headings"
    found=0
    while IFS= read -r h; do
      found=1
      if ! printf '%s\n' "$h" | $GREP -qE '^## .+ \(step [0-9]+[a-z]?\)$'; then
        fail "$f: the heading '$h' is not of the form '## <name> (step N)', so no step runs it"
        continue
      fi
      sec=${h#"## "}
      $GREP -qF "\`$sec\`" "$skill" || fail "$f: the user-level $p skill never names the section '$sec', so that step never runs"
    done <"$tmp/headings"
    [ "$found" = 1 ] || warn "$f has no '## <name> (step N)' section, so none of its steps run"
  done
fi

# --- 5. SETUP.md step 7's commands ------------------------------------------

# The three greps, copied exactly from SETUP.md step 7. Each must print nothing.
tokens=$($GREP -rnE --exclude-dir=worktrees '\{\{[A-Z][A-Z0-9_]*\}\}' CLAUDE.md .claude .mcp.json agent_docs scripts/setup-memory-symlink.sh scripts/translate.py 2>/dev/null)
markers=$($GREP -rn --exclude-dir=worktrees -F '[kit:' CLAUDE.md .claude .mcp.json agent_docs scripts/setup-memory-symlink.sh scripts/translate.py 2>/dev/null)
nones=$($GREP -rnx 'none' CLAUDE.md .claude/open-pr.md .claude/release.md .claude/skills 2>/dev/null)
[ -z "$tokens" ] || fail_hits "{{TOKEN}} left:" "$tokens"
[ -z "$markers" ] || fail_hits "[kit:] marker left:" "$markers"
[ -z "$nones" ] || fail_hits "stray 'none' left:" "$nones"

# The JSON files that exist parse.
for f in .claude/settings.json .mcp.json; do
  [ ! -f "$f" ] || jq empty "$f" 2>/dev/null || fail "$f does not parse as JSON"
done

# Every symlink resolves: this prints the broken ones.
broken=$(find -L .claude/skills -type l 2>/dev/null)
[ -z "$broken" ] || fail_hits "broken symlinks under .claude/skills:" "$broken"

# --- 6. Dead names ----------------------------------------------------------

if [ -f .claude/settings.json ] && jq -e '[.. | objects | select(has("matcher")) | .matcher | select(type == "string" and contains("MultiEdit"))] | length > 0' .claude/settings.json >/dev/null 2>&1; then
  fail ".claude/settings.json: a hook matcher names MultiEdit, a tool that no longer exists (use Edit|Write)"
fi

# --- 7. Rules ---------------------------------------------------------------

# bad_keys <file>: prints each top-level frontmatter key other than paths (as check 8 of
# tools/check.sh reads them).
bad_keys() {
  awk -v allowed="paths" '
    BEGIN { n = split(allowed, a, " "); for (i = 1; i <= n; i++) ok[a[i]] = 1 }
    { sub(/\r$/, "") }
    NR == 1 { if ($0 != "---") exit; infm = 1; next }
    infm && $0 == "---" { exit }
    infm && /^[A-Za-z_][A-Za-z0-9_-]*:/ { k = $0; sub(/:.*/, "", k); if (!(k in ok)) print k }
  ' "$1"
}

# paths_of <file>: prints "<pattern><tab><expansion>" for each pattern under the frontmatter's
# paths key, a block list, a [flow, list] or one string, one line per brace expansion
# ("*.{ts,tsx}" is two), because Claude Code expands braces and git's glob does not.
paths_of() {
  awk -v sq="'" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    function item(p,   q, rest, j) {
      p = trim(p)
      q = substr(p, 1, 1)
      if (q == "\"" || q == sq) {
        rest = substr(p, 2)
        j = index(rest, q)
        p = (j > 0) ? substr(rest, 1, j - 1) : rest
      } else {
        sub(/[ \t]+#.*$/, "", p)
      }
      if (p != "") expand(p, p, 1)
    }
    function inline(v,   i, c, depth, start, quote) {
      v = trim(v)
      if (substr(v, 1, 1) == "[" && substr(v, length(v), 1) == "]") v = substr(v, 2, length(v) - 2)
      start = 1; depth = 0; quote = ""
      for (i = 1; i <= length(v) + 1; i++) {
        c = substr(v, i, 1)
        if (quote != "") { if (c == quote) quote = ""; continue }
        if (c == "\"" || c == sq) quote = c
        else if (c == "{") depth++
        else if (c == "}") depth--
        else if (i == length(v) + 1 || (c == "," && depth == 0)) { item(substr(v, start, i - start)); start = i + 1 }
      }
    }
    # expand(orig, s, from): prints orig and each brace expansion of s, looking for braces from
    # position "from" on. A brace pair with no top-level comma stays literal.
    function expand(orig, s, from,   rest, lb, rb, i, c, depth, pre, body, post, commas, start) {
      rest = substr(s, from)
      lb = index(rest, "{")
      if (lb == 0) { print orig "\t" s; return }
      lb = from + lb - 1
      depth = 0; rb = 0
      for (i = lb; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "{") depth++
        else if (c == "}") { depth--; if (depth == 0) { rb = i; break } }
      }
      if (rb == 0) { print orig "\t" s; return }
      pre = substr(s, 1, lb - 1)
      body = substr(s, lb + 1, rb - lb - 1)
      post = substr(s, rb + 1)
      commas = 0; depth = 0
      for (i = 1; i <= length(body); i++) {
        c = substr(body, i, 1)
        if (c == "{") depth++
        else if (c == "}") depth--
        else if (c == "," && depth == 0) commas++
      }
      if (commas == 0) { expand(orig, s, rb + 1); return }
      start = 1; depth = 0
      for (i = 1; i <= length(body) + 1; i++) {
        c = substr(body, i, 1)
        if (c == "{") depth++
        else if (c == "}") depth--
        else if (i == length(body) + 1 || (c == "," && depth == 0)) { expand(orig, pre substr(body, start, i - start) post, length(pre) + 1); start = i + 1 }
      }
    }
    { sub(/\r$/, "") }
    NR == 1 { if ($0 != "---") exit; infm = 1; next }
    infm && $0 == "---" { exit }
    infm && /^paths:/ { inpaths = 1; v = $0; sub(/^paths:/, "", v); if (trim(v) != "") inline(v); next }
    infm && inpaths && /^[ \t]*-([ \t]|$)/ { v = $0; sub(/^[ \t]*-/, "", v); item(v); next }
    infm && /^[A-Za-z_]/ { inpaths = 0 }
  ' "$1"
}

if [ -d .claude/rules ]; then
  find -L .claude/rules -type f -name '*.md' | sort >"$tmp/rules"
  while IFS= read -r r; do
    for k in $(bad_keys "$r"); do
      fail "$r: frontmatter key '$k' is not one Claude Code reads in rule files (only paths is)"
    done
    [ "$in_git" = 1 ] || continue
    paths_of "$r" >"$tmp/paths"
    cur=""
    hit=0
    while IFS=$'\t' read -r orig ex; do
      if [ "$orig" != "$cur" ]; then
        [ -z "$cur" ] || [ "$hit" = 1 ] || warn "$r: the paths pattern '$cur' matches no file (fine in a project with no such code yet, otherwise the pattern is dead)"
        cur=$orig
        hit=0
      fi
      [ "$hit" = 1 ] || [ -z "$(git ls-files --cached --others --exclude-standard -- ":(glob)$ex" 2>/dev/null | head -n 1)" ] || hit=1
    done <"$tmp/paths"
    [ -z "$cur" ] || [ "$hit" = 1 ] || warn "$r: the paths pattern '$cur' matches no file (fine in a project with no such code yet, otherwise the pattern is dead)"
  done <"$tmp/rules"
fi

# --- 8. Leftovers -----------------------------------------------------------

[ ! -e .claude/test-commands ] || note ".claude/test-commands: nothing reads it any more, so it can be deleted"

if [ "$fails" -gt 0 ]; then
  echo "$fails check(s) failed"
  exit 1
fi
echo "project checks passed"
