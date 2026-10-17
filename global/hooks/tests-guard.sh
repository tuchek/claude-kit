#!/bin/bash
# PreToolUse hook for the `tests` agent. Lets Bash run only the repo's approved
# test commands (<repo>/.claude/test-commands, one per line) and `git status --short`.
# Exit 0 passes the command on to the normal permission check; exit 2 blocks it and
# hands stderr to the agent. Fails closed: any other exit status becomes 2, because a
# hook that fails any other way lets the command run.

set -euo pipefail
set -f

trap 'ec=$?; if [ "$ec" -ne 0 ] && [ "$ec" -ne 2 ]; then exit 2; fi' EXIT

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
  local s re_tail re_err
  s=$(trim "$1")
  re_tail='^(.*[^[:space:]])[[:space:]]+\|[[:space:]]+tail[[:space:]]+-(n[[:space:]]+)?[0-9]+$'
  re_err='^(.*[^[:space:]])[[:space:]]+2>&1$'
  if [[ $s =~ $re_tail ]]; then
    s=${BASH_REMATCH[1]}
  fi
  if [[ $s =~ $re_err ]]; then
    s=${BASH_REMATCH[1]}
  fi
  printf '%s' "$s"
}

# Extra arguments after an approved line: no shell metacharacters, no write or watch flags.
args_safe() {
  local r=$1 w
  case $r in
    *[\;\&\|\<\>\$\(\)\\\`]*) return 1 ;;
    *$'\n'* | *$'\r'*) return 1 ;;
  esac
  for w in $r; do
    w=${w//[\'\"]/}
    case $w in
      -u | --update* | --watch* | --ui | --ui=*) return 1 ;;
    esac
  done
  return 0
}

input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')

[ -n "$cmd" ] || block "no command in the hook input"
[ -n "$cwd" ] || block "no cwd in the hook input"

dir=$cwd

# Optional leading `cd <path> && ` (relative, absolute or ~/).
re_cd='^cd[[:space:]]+([A-Za-z0-9_./~@+=,:%-]+)[[:space:]]+&&[[:space:]]+(.+)$'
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
  dir=$target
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
  re_comment='^(.*[^[:space:]])[[:space:]]+#.*$'
  if [[ $line =~ $re_comment ]]; then
    line=${BASH_REMATCH[1]}
  fi
  shown=$line
  line=$(strip_tail "$line")
  [ -n "$line" ] || continue
  approved_list=$approved_list"  $shown"$'\n'
  if [ "$stripped" = "$line" ]; then
    exit 0
  fi
  if [[ $stripped == "$line "* ]]; then
    rest=${stripped#"$line "}
    if args_safe "$rest"; then
      exit 0
    fi
  fi
done <"$file"

if [ -z "$approved_list" ]; then
  block "no approved test commands in $file" "The file has no command lines."
fi
block "command not approved: $cmd" "Approved lines in $file (extra arguments are allowed, but no ; & | < > \$ ( ) \\ backtick or newline, and no -u, --update*, --watch* or --ui):
$approved_list"
