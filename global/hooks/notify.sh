#!/bin/bash
# Notification hook — signals Touch Bar dino animation with the reason
msg=$(jq -r '.message // empty' 2>/dev/null)
tmp=$(mktemp ~/.claude/touchbar-attention.XXXXXX)
printf '%s' "$msg" > "$tmp"
mv -f "$tmp" ~/.claude/touchbar-attention
exit 0
