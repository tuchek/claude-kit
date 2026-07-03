#!/bin/bash
# SessionStart hook — injects the session-start scan (branch, status, PRs, active plan)
# so Claude doesn't spend tool calls on recon. Plain stdout becomes session context.

input=$(cat)
cwd=$(echo "$input" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null

# Only useful inside a git repo
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

branch=$(git branch --show-current 2>/dev/null)
[ -z "$branch" ] && branch="(detached)"

status=$(git status --short 2>/dev/null | head -15)
[ -z "$status" ] && status="clean"

tracking=$(git status -sb 2>/dev/null | head -1 | grep -o '\[.*\]')

# Open PRs (one network call, short timeout via gh's own failure handling)
prs=""
if command -v gh >/dev/null 2>&1; then
  prs=$(gh pr list --state open --limit 5 --json number,title,headRefName \
    --jq '.[] | "#\(.number) \(.title) [\(.headRefName)]"' 2>/dev/null)
fi
[ -z "$prs" ] && prs="none"

# Active plan: agent_docs/plans/<branch sans prefix>.md or <branch with / -> ->.md
plan="none"
if [ -d "agent_docs/plans" ]; then
  short="${branch#*/}"
  flat=$(echo "$branch" | tr '/' '-')
  for candidate in "agent_docs/plans/$short.md" "agent_docs/plans/$flat.md" "agent_docs/plans/$branch.md"; do
    if [ -f "$candidate" ]; then
      plan="$candidate"
      break
    fi
  done
fi

echo "SESSION-START SCAN (auto-injected by hook — do NOT re-run these commands; report this to the user and ask what to work on):"
echo "Branch: $branch $tracking"
echo "Working tree:"
echo "$status"
echo "Open PRs: "
echo "$prs"
echo "Active plan file: $plan"
exit 0
