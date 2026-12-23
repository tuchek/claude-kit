#!/bin/bash
# SessionStart hook — injects the session-start scan (branch, status, PRs)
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

echo "SESSION-START SCAN (context from a hook: do not run these commands again, and mention this only when it matters to the task):"
echo "Branch: $branch $tracking"
echo "Working tree:"
echo "$status"
echo "Open PRs: "
echo "$prs"
exit 0
