#!/bin/bash
# Prints what /handoff and /build decide on: the context size, read from the session's
# transcript, and where git stands in the current folder.
#
#   state.sh <session id>
#
# Always exits 0: /handoff runs it while the skill loads, and a failing command there stops the
# skill. The transcript's format is internal to Claude Code, so a size it cannot read is
# reported as unknown.

cfg=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
session=${1:-}

size=
if [ -n "$session" ] && command -v jq >/dev/null 2>&1; then
  for t in "$cfg"/projects/*/"$session".jsonl; do
    [ -f "$t" ] || continue
    # The last 4 MB hold the latest answer. The line cut at the start does not parse and is skipped.
    size=$(tail -c 4000000 "$t" | jq -rR '
      fromjson?
      | if .type == "system" and .subtype == "compact_boundary" then "compacted"
        elif .type == "assistant" and (.isSidechain | not) then
          (.message.usage // empty)
          | (.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.output_tokens // 0)
          | select(. > 0)
        else empty end' 2>/dev/null | tail -n 1)
  done
fi
case $size in
  compacted) echo "Context: just compacted, no answer since" ;;
  '' | *[!0-9]*) echo "Context: unknown (/context shows it)" ;;
  *) echo "Context: about $(((size + 500) / 1000))k tokens" ;;
esac

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(git branch --show-current)
  echo "Folder: $(git rev-parse --show-toplevel)"
  echo "Branch: ${branch:-(detached)}, $(git status --porcelain | wc -l | tr -d ' ') uncommitted file(s)"
  git worktree list | grep -F '/.claude/worktrees/' | sed 's/^/Worktree: /'
  if [ -n "$branch" ]; then
    grep -lE "^Branch: \`?$branch\`?( |\$)" "$cfg"/plans/*.md 2>/dev/null | sed 's/^/Plan of this branch: /'
  fi
fi
exit 0
