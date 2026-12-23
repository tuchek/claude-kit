#!/bin/bash
# Copies the live machine config (~/.claude, or $CLAUDE_CONFIG_DIR) into global/.
#
#   tools/snapshot.sh           refresh global/ from the live files
#   tools/snapshot.sh --check   change nothing: print one "drift:" line per path whose
#                               live copy differs from global/, or "no drift"; exit 1 on drift
#
# What goes where (SETUP.md, "Updating the snapshot"):
#   CLAUDE.md             copied as global/CLAUDE.global.md: under its live name the file
#                         would load as project instructions in every session that reads a
#                         file under global/, so only the copy carries another name. The
#                         output still calls it CLAUDE.md, the config's name
#   settings.json         through jq, without "autoMode" (machine-local notes) and with
#                         "model" and "modelSettings" kept at the values global/settings.json
#                         already has: the model and the saved effort levels belong to the
#                         machine, so a snapshot never carries them
#   hooks/*.sh            synced, an entry removed from the live config is removed here
#   skills/               synced without synced/ (the claude.ai account skills) and .trash/
#   agents/               synced
# Nothing outside those five paths is read, and the live config is never written.

set -euo pipefail
export LC_ALL=C

KIT=$(cd "$(dirname "$0")/.." && pwd -P)
GLOBAL=$KIT/global
CFG=${CLAUDE_CONFIG_DIR:-$HOME/.claude}

usage() {
  echo "usage: tools/snapshot.sh [--check]" >&2
  exit 2
}

die() {
  echo "snapshot: $1" >&2
  exit 2
}

check=0
case ${1:-} in
  "") ;;
  --check) check=1 ;;
  *) usage ;;
esac
[ "$#" -le 1 ] || usage

command -v jq >/dev/null || die "jq is not on PATH"
command -v rsync >/dev/null || die "rsync is not on PATH"
[ -d "$CFG" ] || die "no config folder at $CFG"
for p in CLAUDE.md settings.json; do
  [ -f "$CFG/$p" ] || die "$CFG/$p is missing"
done
for p in hooks skills agents; do
  [ -d "$CFG/$p" ] || die "$CFG/$p is missing"
done

# build <dest>: lays the snapshot of the live config out under <dest>, which holds
# CLAUDE.global.md, settings.json, hooks/, skills/ and agents/.
build() {
  local dest=$1 kept
  mkdir -p "$dest/hooks" "$dest/skills" "$dest/agents"

  cp "$CFG/CLAUDE.md" "$dest/CLAUDE.global.md"

  # Read the kit's machine keys before anything is written: <dest> may be global/ itself.
  kept='{}'
  if [ -f "$GLOBAL/settings.json" ]; then
    kept=$(jq -c '{model, modelSettings}' "$GLOBAL/settings.json")
  fi
  jq --argjson kept "$kept" '
    del(.autoMode)
    | reduce ("model", "modelSettings") as $k (.; if $kept[$k] == null then del(.[$k]) else .[$k] = $kept[$k] end)
  ' "$CFG/settings.json" >"$dest/settings.json.new"
  mv "$dest/settings.json.new" "$dest/settings.json"

  rsync -a --delete --include '*.sh' --exclude '*' "$CFG/hooks/" "$dest/hooks/"
  rsync -a --delete --exclude synced --exclude .trash --exclude .DS_Store --exclude __pycache__ "$CFG/skills/" "$dest/skills/"
  rsync -a --delete --exclude .DS_Store "$CFG/agents/" "$dest/agents/"
}

if [ "$check" = 0 ]; then
  build "$GLOBAL"
  echo "global/ refreshed from $CFG: review it with git status and git diff"
  exit 0
fi

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
build "$stage"

# Every file either side holds, relative to its root. Only the five mapped paths count on
# the global/ side, and only what a snapshot would write: a stray file there is not drift.
paths=$(
  {
    (cd "$stage" && find . -type f ! -name .DS_Store ! -path '*/__pycache__/*')
    (cd "$GLOBAL" && find CLAUDE.global.md settings.json hooks skills agents -type f ! -name .DS_Store ! -path '*/__pycache__/*' 2>/dev/null)
  } | sed 's|^\./||' | sort -u
)

drift=0
while IFS= read -r p; do
  [ -n "$p" ] || continue
  case $p in
    hooks/*/* | skills/synced/* | skills/.trash/*) continue ;;
    hooks/*.sh) ;;
    hooks/*) continue ;;
  esac
  live=$stage/$p
  snap=$GLOBAL/$p
  # global/ stores the config's CLAUDE.md as CLAUDE.global.md; the lines name the config's file.
  shown=$p
  [ "$p" = CLAUDE.global.md ] && shown=CLAUDE.md
  if [ ! -f "$live" ]; then
    echo "drift: $shown (only in global/)"
    drift=1
  elif [ ! -f "$snap" ]; then
    echo "drift: $shown (only in the live config)"
    drift=1
  elif [ "$p" = settings.json ]; then
    [ "$(jq -S . "$live")" = "$(jq -S . "$snap")" ] || {
      echo "drift: $shown"
      drift=1
    }
  elif ! cmp -s "$live" "$snap"; then
    echo "drift: $shown"
    drift=1
  fi
done <<EOF
$paths
EOF

if [ "$drift" = 0 ]; then
  echo "no drift"
fi
exit "$drift"
