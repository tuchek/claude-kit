#!/bin/bash
# PreToolUse hook for the `tests` agent. Lets Bash run only the repo's approved
# test commands (<repo>/.claude/test-commands, one per line) and `git status --short`.
# An approved line runs exactly as written. It may hold one <filter> slot, which
# takes one argument and nothing else. Exit 0 passes the command on to the normal
# permission check; exit 2 blocks it and hands stderr to the agent. Fails closed:
# any other exit status becomes 2, because a hook that fails any other way lets
# the command run.

set -euo pipefail
set -f
export LC_ALL=C

trap 'ec=$?; if [ "$ec" -ne 0 ] && [ "$ec" -ne 2 ]; then exit 2; fi' EXIT

slot='<filter>'
re_bare='^[A-Za-z0-9_./:@,+-]+$'
re_cd='^cd[[:space:]]+([A-Za-z0-9_./~@+=,:%-]+)[[:space:]]+&&[[:space:]]+(.+)$'
re_tail='^(.*[^[:space:]])[[:space:]]+\|[[:space:]]+tail[[:space:]]+-(n[[:space:]]+)?[0-9]+$'
re_err='^(.*[^[:space:]])[[:space:]]+2>&1$'

block() {
  echo "tests-guard: $1" >&2
  if [ -n "${2:-}" ]; then
    echo "$2" >&2
  fi
  exit 2
}

trim() {
  local s=$1
  s=${s#"${s%%[![:space:]]*}"}
  s=${s%"${s##*[![:space:]]}"}
  printf '%s' "$s"
}

# Strip an optional trailing `| tail -n N` / `| tail -N`, then an optional `2>&1`.
strip_tail() {
  local s
  s=$(trim "$1")
  if [[ $s =~ $re_tail ]]; then
    s=${BASH_REMATCH[1]}
  fi
  if [[ $s =~ $re_err ]]; then
    s=${BASH_REMATCH[1]}
  fi
  printf '%s' "$s"
}

# One argument for a <filter> slot: bare [A-Za-z0-9_./:@,+-]+, or single-quoted with no
# ' or newline inside. Without its quotes it must not start with - or contain =. No bare *:
# the shell would glob it into extra arguments, so a pattern goes in single quotes.
filter_ok() {
  local a=$1 inner
  [ -n "$a" ] || return 1
  if [[ $a =~ $re_bare ]]; then
    inner=$a
  elif [ "${#a}" -ge 3 ] && [ "${a:0:1}" = "'" ] && [ "${a: -1}" = "'" ]; then
    inner=${a:1:${#a}-2}
    case $inner in
      *"'"* | *$'\n'*) return 1 ;;
    esac
  else
    return 1
  fi
  case $inner in
    -* | *=*) return 1 ;;
  esac
  return 0
}

# $1: approved line (tail stripped), $2: command (tail stripped).
line_matches() {
  local l=$1 c=$2 pre post mid
  if [[ $l != *"$slot"* ]]; then
    [ "$c" = "$l" ]
    return
  fi
  pre=${l%%"$slot"*}
  post=${l#*"$slot"}
  case $post in
    *"$slot"*) return 1 ;;
  esac
  [ "${#c}" -gt $((${#pre} + ${#post})) ] || return 1
  [[ $c == "$pre"* ]] || return 1
  [[ $c == *"$post" ]] || return 1
  mid=${c:${#pre}:$((${#c} - ${#pre} - ${#post}))}
  filter_ok "$mid"
}

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')

[ -n "$cmd" ] || block "no command in the hook input"
[ -n "$cwd" ] || block "no cwd in the hook input"

dir=$cwd

# Optional leading `cd <path> && ` (relative, absolute or ~/). The target must be the
# cwd's repo, inside it (worktrees), or a sibling repo in the same parent directory;
# when the cwd is not in a repo, inside the cwd.
if [[ $cmd =~ $re_cd ]]; then
  target=${BASH_REMATCH[1]}
  cmd=${BASH_REMATCH[2]}
  case $target in
    "~") target=$HOME ;;
    "~/"*) target=$HOME/${target#"~/"} ;;
    "~"*) block "cd target not allowed: $target" ;;
    /*) ;;
    *) target=$cwd/$target ;;
  esac
  [ -d "$target" ] || block "cd target is not a directory: $target"

  cwd_phys=""
  tgt_phys=""
  if ! cwd_phys=$(cd "$cwd" 2>/dev/null && pwd -P); then
    block "cwd is not accessible: $cwd"
  fi
  if ! tgt_phys=$(cd "$target" 2>/dev/null && pwd -P); then
    block "cd target is not accessible: $target"
  fi

  ok=0
  cwd_root=""
  if cwd_root=$(git -C "$cwd_phys" rev-parse --show-toplevel 2>/dev/null); then
    cwd_root=$(cd "$cwd_root" && pwd -P)
    tgt_root=""
    if ! tgt_root=$(git -C "$tgt_phys" rev-parse --show-toplevel 2>/dev/null); then
      block "cd target is not inside a git repository: $tgt_phys"
    fi
    tgt_root=$(cd "$tgt_root" && pwd -P)
    case $tgt_root in
      "$cwd_root" | "$cwd_root"/*) ok=1 ;;
    esac
    if [ "${tgt_root%/*}" = "${cwd_root%/*}" ]; then
      ok=1
    fi
  else
    case $tgt_phys in
      "$cwd_phys" | "$cwd_phys"/*) ok=1 ;;
    esac
  fi
  [ "$ok" = 1 ] || block "cd target is outside the workspace: $tgt_phys" "Allowed: the cwd's repo, a worktree inside it, or a sibling repo in the same parent directory."
  dir=$tgt_phys
fi

cmd=$(trim "$cmd")

if [ "$cmd" = "git status --short" ]; then
  exit 0
fi

root=""
if ! root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null); then
  block "not inside a git repository: $dir"
fi
file=$root/.claude/test-commands

[ -f "$file" ] || block "no approved test commands: $file does not exist" "Add the repo's test commands there, one per line."

stripped=$(strip_tail "$cmd")
[ -n "$stripped" ] || block "empty command"

approved_list=""
while IFS= read -r line || [ -n "$line" ]; do
  line=${line%$'\r'}
  line=$(trim "$line")
  case $line in
    "" | "#"*) continue ;;
  esac
  # A comment starts at the first whitespace followed by #, as in the shell.
  line=${line%%" #"*}
  line=${line%%$'\t#'*}
  line=$(trim "$line")
  [ -n "$line" ] || continue
  shown=$line
  line=$(strip_tail "$line")
  [ -n "$line" ] || continue
  approved_list=$approved_list"  $shown"$'\n'
  if line_matches "$line" "$stripped"; then
    exit 0
  fi
done <"$file"

if [ -z "$approved_list" ]; then
  block "no approved test commands in $file" "The file has no command lines."
fi
block "command not approved: $cmd" "Approved lines in $file (a line runs exactly as written; <filter> takes one test name, suite or path, bare or in single quotes, not starting with - or containing =):
$approved_list"
