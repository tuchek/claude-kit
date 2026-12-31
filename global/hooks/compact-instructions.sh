#!/bin/bash
# PreCompact hook. What it prints becomes instructions for the compaction summary, next to
# whatever the user typed after /compact, so a bare /compact keeps what the next step needs.
# Claude Code cuts the text at 10,000 characters. Never exit 2: that blocks the compaction.

cat <<'EOF'
The same session carries on from this summary: write what its next step needs, not a history. What the user typed after /compact comes first.

Keep exactly, never shortened or rounded:
- The full path of the plan, when one is being written or built, and which of the two. The plan holds the state, once it is being built in its Status section, so say to read it first and do not repeat what it says.
- Every agent, workflow and background command still running: its id, branch, worktree and what it owes.
- Any agent report that has arrived and is neither acted on nor in the plan: in full.
- A block that opens with the line "Hand-off" in one of Claude's last messages: word for word. Where something that came in later differs, the later one holds.
- The user's decisions, and the requests and limits that still hold: what waits for their own word, the language and style of answers, how to run slow commands.
- What is hard to find again: branches, commits, PR numbers, paths, the scratch folder and the files in it that are still needed.
- The next step and the command that starts it, and whether the user has already asked for it.

Drop file contents, diffs, command output, research notes and skill texts: they are on disk or can be loaded again. Drop how decisions were reached.
EOF
exit 0
