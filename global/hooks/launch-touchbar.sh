#!/bin/bash
BINARY=$HOME/Desktop/Repos/ClaudeTouchBar/.build/debug/ClaudeTouchBar
pgrep -x ClaudeTouchBar >/dev/null 2>&1 && exit 0
[ -x "$BINARY" ] && nohup "$BINARY" >/dev/null 2>&1 &
exit 0
