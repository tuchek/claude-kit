#!/bin/bash
# Batch runner for the autopilot skill. Starts a fresh `claude -p "/autopilot <N>"`
# per issue, one at a time, reads the last line of its output and labels the issue to
# match: autopilot:pr, or autopilot:blocked plus the reason as a comment.
# Usage: run.sh [-C <repo>] <issue>...   (default repo: the current directory)
# AUTOPILOT_ARGS adds flags to claude, split on whitespace (no quoted values), e.g.
# AUTOPILOT_ARGS="--max-budget-usd 15 --max-turns 200". Logs go to
# ~/.claude/autopilot-logs/<repo>-<N>-<timestamp>.log. Exits 0 only if every ticket
# opened a PR; a run that leaves the tree dirty stops the batch.

set -euo pipefail

re_result='^AUTOPILOT: (pr|blocked) (.*)$'
tilde='~'

usage() {
  echo "usage: run.sh [-C <repo>] <issue>..." >&2
  exit 2
}

die() {
  echo "autopilot: $1" >&2
  exit 2
}

# True when the working tree has changes or untracked files.
dirty() {
  [ -n "$(git status --porcelain)" ]
}

# A gh failure after a run only warns: the PR may already exist, so the batch goes on.
warn() {
  echo "autopilot: $1" >&2
}

repo=$PWD
while getopts "C:" opt; do
  case $opt in
    C) repo=$OPTARG ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[ "$#" -gt 0 ] || usage
for n in "$@"; do
  [[ $n =~ ^[0-9]+$ ]] || die "not an issue number: $n"
done
issues=("$@")

command -v claude >/dev/null || die "claude is not on PATH"
command -v gh >/dev/null || die "gh is not on PATH"

root=$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $repo"
cd "$root"
name=$(basename "$root")

if dirty; then
  die "$name has uncommitted changes; commit or stash them first"
fi

# Remember where the batch started: a branch, or a bare commit when HEAD is detached.
start=$(git symbolic-ref --short -q HEAD || true)
detached=""
if [ -z "$start" ]; then
  start=$(git rev-parse HEAD)
  detached=1
fi

# Stop the batch after issue index $1: list what was left undone, then exit 1.
stop_after() {
  local k
  for ((k = $1 + 1; k < ${#issues[@]}; k++)); do
    echo "autopilot: #${issues[$k]} skipped"
  done
  exit 1
}

back_to_start() {
  if [ -n "$detached" ]; then
    git switch -q --detach "$start"
  else
    git switch -q "$start"
  fi
}

# Create the labels first so a new repo works. Nothing has run yet, so failing is fine.
gh label create autopilot:pr --force --color 0E8A16 --description "Autopilot opened a PR" >/dev/null \
  || die "gh label create failed (is gh logged in with access to this repo?)"
gh label create autopilot:blocked --force --color D93F0B --description "Autopilot stopped, needs a human" >/dev/null \
  || die "gh label create failed (is gh logged in with access to this repo?)"

log_dir=$HOME/.claude/autopilot-logs
mkdir -p "$log_dir"

extra=()
read -r -a extra <<<"${AUTOPILOT_ARGS:-}"

failed=0
for ((i = 0; i < ${#issues[@]}; i++)); do
  n=${issues[$i]}
  log=$log_dir/$name-$n-$(date +%Y%m%d-%H%M%S).log
  err=$log.err

  # stdin is closed so claude never reads the terminal. stdout is what gets parsed;
  # stderr goes to a side file so a stray warning cannot hide the result line.
  code=0
  claude -p "/autopilot $n" ${extra[@]+"${extra[@]}"} </dev/null 2>"$err" | tee "$log" || code=${PIPESTATUS[0]}

  # The result is the last non-empty line of stdout, minus CRs and trailing blanks.
  last=$(tr -d '\r' <"$log" | awk 'NF { l = $0 } END { print l }')
  last=${last%"${last##*[![:space:]]}"}

  if [ -s "$err" ]; then
    { echo "--- stderr ---"; cat "$err"; } >>"$log"
    cat "$err" >&2
  fi
  rm -f "$err"

  # No result line counts as blocked. A matched line wins over a nonzero exit: the PR may be open.
  kind=blocked
  detail="no result line (exit $code)"
  if [[ $last =~ $re_result ]]; then
    kind=${BASH_REMATCH[1]}
    detail=${BASH_REMATCH[2]}
  fi

  if [ "$kind" = pr ]; then
    gh issue edit "$n" --add-label autopilot:pr >/dev/null || warn "could not label #$n"
    echo "autopilot: #$n pr $detail"
  else
    failed=1
    # The comment is public: the reason only, with the home directory shortened.
    clean=${detail//"$HOME"/$tilde}
    gh issue edit "$n" --add-label autopilot:blocked >/dev/null || warn "could not label #$n"
    gh issue comment "$n" --body "Autopilot blocked: $clean" >/dev/null || warn "could not comment on #$n"
    echo "autopilot: #$n blocked $detail (log: $log)"
  fi

  # Next run starts from a clean tree on the starting branch, or the batch stops here.
  if dirty; then
    warn "$name is not clean after #$n (on branch '$(git branch --show-current)'), stopping"
    stop_after "$i"
  fi
  if ! back_to_start; then
    warn "could not switch back to $start after #$n, stopping"
    stop_after "$i"
  fi
done

exit "$failed"
