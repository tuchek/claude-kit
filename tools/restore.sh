#!/bin/bash
# Installs the machine config in global/ into ~/.claude (or $CLAUDE_CONFIG_DIR).
#
#   tools/restore.sh [--replace] [--dry-run]
#
# The units are CLAUDE.md (kept in global/ as CLAUDE.global.md, so that it does not load as
# project instructions there; it is installed as CLAUDE.md), each hooks/*.sh, each skills/<name>/ folder, each agents/*.md
# and settings.json. For each one:
#   missing on this machine  installed
#   identical                skipped
#   different                kept as it is and reported as "kept yours:"; with --replace
#                            moved to backups/kit-<timestamp>/ in the config folder first,
#                            then replaced
# Nothing the kit lacks is ever deleted. --dry-run prints what would happen and writes nothing.
#
# settings.json: "model" and "autoMode" belong to the machine, so the live values carry over
# into what is compared and into what --replace installs. So does "modelSettings" (the saved
# effort levels) when the machine has one: a machine without it gets the kit's.
# When the Touch Bar app is not at $CLAUDE_KIT_TOUCHBAR_APP (default
# ~/Applications/ClaudeTouchBar.app), the settings written hold no hook, status line, plugin or
# marketplace entry that names it.
#
# Tools and plugins are not part of this: see "New machine restore" in SETUP.md.

set -euo pipefail
export LC_ALL=C

KIT=$(cd "$(dirname "$0")/.." && pwd -P)
GLOBAL=$KIT/global
CFG=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
TOUCHBAR=${CLAUDE_KIT_TOUCHBAR_APP:-$HOME/Applications/ClaudeTouchBar.app}

usage() {
  echo "usage: tools/restore.sh [--replace] [--dry-run]" >&2
  exit 2
}

die() {
  echo "restore: $1" >&2
  exit 2
}

replace=0
dry=0
for a in "$@"; do
  case $a in
    --replace) replace=1 ;;
    --dry-run) dry=1 ;;
    *) usage ;;
  esac
done

command -v jq >/dev/null || die "jq is not on PATH"
[ -d "$GLOBAL" ] || die "no global/ folder in $KIT"
if [ -f "$CFG/settings.json" ] && ! jq empty "$CFG/settings.json" 2>/dev/null; then
  die "$CFG/settings.json does not parse as JSON: fix it or move it away first"
fi

installed=0
replaced=0
kept=0
same=0
backup=$CFG/backups/kit-$(date +%Y%m%d-%H%M%S)

# Keeps the live unit under the backup folder, at the same relative path.
backup_unit() {
  local to=$backup/$1
  [ ! -e "$to" ] || die "$to already exists: run again in a second"
  mkdir -p "$(dirname "$to")"
  mv "$CFG/$1" "$to"
}

# The path of a unit inside global/: CLAUDE.md is stored there as CLAUDE.global.md.
src_of() {
  case $1 in
    CLAUDE.md) echo CLAUDE.global.md ;;
    *) echo "$1" ;;
  esac
}

# Copies a unit from global/ into the config folder: a file, or a folder's contents.
copy_unit() {
  local src
  src=$GLOBAL/$(src_of "$1")
  if [ -d "$src" ]; then
    mkdir -p "$CFG/$1"
    cp -R "$src/." "$CFG/$1/"
  else
    mkdir -p "$(dirname "$CFG/$1")"
    cp "$src" "$CFG/$1"
  fi
}

# True when the live unit matches global/'s copy. Editor and cache junk does not count.
unit_same() {
  local src
  src=$GLOBAL/$(src_of "$1")
  if [ -d "$src" ]; then
    diff -rq -x .DS_Store -x __pycache__ "$src" "$CFG/$1" >/dev/null 2>&1
  else
    cmp -s "$src" "$CFG/$1"
  fi
}

# Decides what happens to one unit and, outside --dry-run, does it.
do_unit() {
  local rel=$1
  if [ ! -e "$CFG/$rel" ] && [ ! -L "$CFG/$rel" ]; then
    if [ "$dry" = 1 ]; then
      echo "would install: $rel"
    else
      copy_unit "$rel"
      echo "installed: $rel"
    fi
    installed=$((installed + 1))
  elif unit_same "$rel"; then
    same=$((same + 1))
  elif [ "$replace" = 1 ]; then
    if [ "$dry" = 1 ]; then
      echo "would replace: $rel (yours would go to ${backup#"$CFG"/})"
    else
      backup_unit "$rel"
      copy_unit "$rel"
      echo "replaced: $rel (yours is in ${backup#"$CFG"/}/$rel)"
    fi
    replaced=$((replaced + 1))
  else
    echo "kept yours: $rel"
    kept=$((kept + 1))
  fi
}

# jq program: drops what names the Touch Bar app from settings.
# shellcheck disable=SC2016
no_touchbar='
  def names: tostring | ascii_downcase | contains("claudetouchbar");
  (if has("hooks") then
     .hooks |= (with_entries(.value |= (map(.hooks |= ((. // []) | map(select(names | not)))) | map(select((.hooks | length) > 0))))
                | with_entries(select((.value | length) > 0)))
   else . end)
  | (if (.hooks // {}) == {} then del(.hooks) else . end)
  | with_entries(select(((.key == "statusLine" or .key == "subagentStatusLine") and (.value | names)) | not))
  | (if has("enabledPlugins") then .enabledPlugins |= with_entries(select(.key | names | not)) else . end)
  | (if has("extraKnownMarketplaces") then .extraKnownMarketplaces |= with_entries(select(((.key | names) or (.value | names)) | not)) else . end)
'

# jq program: takes the machine keys from the live file, $live[0]: "model" and "autoMode" absent
# ones included, "modelSettings" only when the file has it.
# shellcheck disable=SC2016
machine_keys='
  $live[0] as $l
  | reduce ("model", "autoMode") as $k (.; if ($l | has($k)) then .[$k] = $l[$k] else del(.[$k]) end)
  | if ($l | has("modelSettings")) then .modelSettings = $l.modelSettings else . end
'

# Prints settings.json in the form this machine would get it.
candidate() {
  local filter=.
  [ -e "$TOUCHBAR" ] || filter=$no_touchbar
  if [ -f "$CFG/settings.json" ]; then
    jq "$filter" "$GLOBAL/settings.json" | jq --slurpfile live "$CFG/settings.json" "$machine_keys"
  else
    jq "$filter" "$GLOBAL/settings.json"
  fi
}

# settings.json is compared and installed in that form, not as global/ holds it.
do_settings() {
  local rel=settings.json want
  want=$(mktemp)
  candidate >"$want"
  if [ ! -e "$CFG/$rel" ]; then
    if [ "$dry" = 1 ]; then
      echo "would install: $rel"
    else
      mkdir -p "$CFG"
      cp "$want" "$CFG/$rel"
      echo "installed: $rel"
    fi
    installed=$((installed + 1))
  elif [ "$(jq -S . "$want")" = "$(jq -S . "$CFG/$rel")" ]; then
    same=$((same + 1))
  elif [ "$replace" = 1 ]; then
    if [ "$dry" = 1 ]; then
      echo "would replace: $rel (yours would go to ${backup#"$CFG"/})"
    else
      backup_unit "$rel"
      cp "$want" "$CFG/$rel"
      echo "replaced: $rel (yours is in ${backup#"$CFG"/}/$rel)"
    fi
    replaced=$((replaced + 1))
  else
    echo "kept yours: $rel"
    kept=$((kept + 1))
  fi
  rm -f "$want"
}

[ -f "$GLOBAL/CLAUDE.global.md" ] && do_unit CLAUDE.md
for f in "$GLOBAL"/hooks/*.sh; do
  [ -f "$f" ] && do_unit "hooks/$(basename "$f")"
done
for d in "$GLOBAL"/skills/*/; do
  [ -d "$d" ] && do_unit "skills/$(basename "$d")"
done
for f in "$GLOBAL"/agents/*.md; do
  [ -f "$f" ] && do_unit "agents/$(basename "$f")"
done
[ -f "$GLOBAL/settings.json" ] && do_settings

if [ "$dry" = 1 ]; then
  echo "would install $installed, would replace $replaced, kept yours $kept, same $same"
else
  echo "installed $installed, replaced $replaced, kept yours $kept, same $same"
fi
if [ ! -e "$TOUCHBAR" ]; then
  echo "no Touch Bar app at $TOUCHBAR: settings.json carries none of its hooks, status line, plugins or marketplace"
fi
[ "$dry" = 1 ] && echo "dry run: nothing was written"
echo "Tools and plugins are not installed by this script: see \"New machine restore\" in SETUP.md"
exit 0
