#!/bin/sh
# Claude Code status line: branch (→ base when PR open) | diff shortstat | ctx% | rate limits | reset countdown

input=$(cat)
echo "$input" > ~/.claude/touchbar-state.json

# Single jq call extracts all fields
eval $(echo "$input" | jq -r '
  "cwd=" + (.cwd // "" | @sh),
  "model=" + (.model.display_name // "" | @sh),
  "ctx=" + (.context_window.used_percentage // "" | tostring | @sh),
  "five_h=" + (.rate_limits.five_hour.used_percentage // "" | tostring | @sh),
  "five_h_reset=" + (.rate_limits.five_hour.resets_at | if type == "number" then floor | tostring else "" end | @sh),
  "seven_d=" + (.rate_limits.seven_day.used_percentage // "" | tostring | @sh),
  "seven_d_reset=" + (.rate_limits.seven_day.resets_at | if type == "number" then floor | tostring else "" end | @sh)
')

if [ -n "$cwd" ]; then
  cd "$cwd" 2>/dev/null || true
fi

branch=$(git branch --show-current 2>/dev/null)
if [ -z "$branch" ]; then
  branch="no-branch"
fi

# Cache gh pr base per branch — avoids ~500ms network call on every refresh
branch_display="$branch"
cache_dir="${TMPDIR:-/tmp}/claude-statusline"
cache_file="$cache_dir/$branch"
if command -v gh >/dev/null 2>&1 && [ "$branch" != "no-branch" ]; then
  if [ -f "$cache_file" ]; then
    base_branch=$(cat "$cache_file")
  else
    mkdir -p "$cache_dir"
    base_branch=$(gh pr view --json baseRefName --jq '.baseRefName' 2>/dev/null)
    echo "$base_branch" > "$cache_file"
  fi
  if [ -n "$base_branch" ]; then
    branch_display="$branch → $base_branch"
  fi
fi

diff_stat=$(git diff --shortstat 2>/dev/null | sed 's/^ //')
if [ -z "$diff_stat" ]; then
  diff_stat="clean"
fi

# Soonest reset wins (matches the app's resets.min()); label which window it is
rst=""
reset_ts=""
reset_win=""
if [ -n "$five_h_reset" ] && [ -n "$seven_d_reset" ]; then
  if [ "$five_h_reset" -le "$seven_d_reset" ]; then
    reset_ts="$five_h_reset"; reset_win="5h"
  else
    reset_ts="$seven_d_reset"; reset_win="7d"
  fi
elif [ -n "$five_h_reset" ]; then
  reset_ts="$five_h_reset"; reset_win="5h"
elif [ -n "$seven_d_reset" ]; then
  reset_ts="$seven_d_reset"; reset_win="7d"
fi
if [ -n "$reset_ts" ]; then
  now=$(date +%s)
  secs=$(( reset_ts - now ))
  if [ "$secs" -gt 0 ]; then
    hrs=$(( secs / 3600 ))
    mins=$(( (secs % 3600) / 60 ))
    if [ "$hrs" -gt 0 ]; then
      rst="reset(${reset_win}):${hrs}h${mins}m"
    else
      rst="reset(${reset_win}):${mins}m"
    fi
  fi
fi

metrics=""
if [ -n "$ctx" ]; then
  metrics="context:$(printf '%.0f' "$ctx")%"
fi
if [ -n "$five_h" ]; then
  if [ -n "$metrics" ]; then metrics="$metrics | "; fi
  metrics="${metrics}5-hour:$(printf '%.0f' "$five_h")%"
fi
if [ -n "$seven_d" ]; then
  if [ -n "$five_h" ]; then
    metrics="$metrics weekly:$(printf '%.0f' "$seven_d")%"
  else
    if [ -n "$metrics" ]; then metrics="$metrics | "; fi
    metrics="${metrics}weekly:$(printf '%.0f' "$seven_d")%"
  fi
fi
if [ -n "$rst" ]; then
  if [ -n "$metrics" ]; then metrics="$metrics | "; fi
  metrics="${metrics}${rst}"
fi

if [ -n "$metrics" ]; then
  echo "${model:+$model | }$branch_display | $diff_stat | $metrics"
else
  echo "${model:+$model | }$branch_display | $diff_stat"
fi
