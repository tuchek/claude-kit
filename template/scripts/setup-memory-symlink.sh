#!/bin/bash
# Links the repo's memory/ folder into Claude Code's auto-memory location.
# Run once per machine after cloning, from the main checkout; a rerun keeps a
# correct link and replaces one that points anywhere else:
#   ./scripts/setup-memory-symlink.sh

set -euo pipefail
export LC_ALL=C

# Claude Code keys memory to the main checkout's real path: symlinks resolved,
# canonical case, and the same folder for every subdirectory and worktree
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd -P)"
MEMORY_DIR="$REPO_DIR/memory"

if [ -f "$REPO_DIR/.git" ]; then
    echo "$REPO_DIR is a worktree, which shares the main checkout's memory: run the main checkout's copy" >&2
    exit 1
fi

if [ ! -d "$MEMORY_DIR" ]; then
    echo "No memory/ folder in $REPO_DIR, nothing to link" >&2
    exit 1
fi

# The folder name of a path with non-ASCII characters depends on their
# Unicode normalization, which this script can't see
case "$REPO_DIR" in
    *[![:print:]]*)
        echo "$REPO_DIR has non-ASCII or control characters: link memory/ by hand" >&2
        exit 1
        ;;
esac

# Claude Code names a project's folder after its path, with every character
# that is not a letter or a digit turned into "-" (/ . _ and spaces alike)
PROJECT_NAME=$(printf '%s' "$REPO_DIR" | sed 's|[^A-Za-z0-9]|-|g')

# Past 200 characters Claude Code cuts the name and appends a hash
if [ "${#PROJECT_NAME}" -gt 200 ]; then
    echo "The folder name for $REPO_DIR is over 200 characters, which Claude Code shortens with a hash: link memory/ by hand" >&2
    exit 1
fi

CLAUDE_PROJECT_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$PROJECT_NAME"
CLAUDE_MEMORY_DIR="$CLAUDE_PROJECT_DIR/memory"

if [ -L "$CLAUDE_MEMORY_DIR" ]; then
    # -ef compares device and inode through the link, so a link to another
    # folder, or to a moved or deleted clone, fails it
    if [ "$CLAUDE_MEMORY_DIR" -ef "$MEMORY_DIR" ]; then
        echo "Already linked: $CLAUDE_MEMORY_DIR -> $(readlink "$CLAUDE_MEMORY_DIR")"
        exit 0
    fi
    echo "Replacing a link to another folder: $CLAUDE_MEMORY_DIR -> $(readlink "$CLAUDE_MEMORY_DIR")"
    rm "$CLAUDE_MEMORY_DIR"
fi

mkdir -p "$CLAUDE_PROJECT_DIR"

# A real folder holds memory Claude Code wrote before the link existed: keep
# it under a new dated name, never inside an older backup
if [ -e "$CLAUDE_MEMORY_DIR" ]; then
    BACKUP="$CLAUDE_MEMORY_DIR.bak.$(date +%Y%m%d-%H%M%S)"
    if [ -e "$BACKUP" ]; then
        echo "$BACKUP already exists: run again in a second" >&2
        exit 1
    fi
    echo "Backing up existing memory to $BACKUP"
    mv "$CLAUDE_MEMORY_DIR" "$BACKUP"
fi

ln -s "$MEMORY_DIR" "$CLAUDE_MEMORY_DIR"
echo "Linked: $CLAUDE_MEMORY_DIR -> $MEMORY_DIR"
