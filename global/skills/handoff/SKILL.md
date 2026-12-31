---
name: handoff
description: Gets a long session ready to be compacted or cleared. Measures the context, says whether to /compact, /clear or carry on, and saves the state to disk, so that the user types one word and pastes nothing. Use when the user asks whether to compact, asks for a compaction prompt or a hand-off, or says how full the context is.
argument-hint: "[what comes next]"
user-invocable: true
allowed-tools: Bash("${CLAUDE_SKILL_DIR}/state.sh" *)
effort: high
---

# Hand Off to a Smaller Context

The session right now:

!`"${CLAUDE_SKILL_DIR}/state.sh" "${CLAUDE_SESSION_ID}"`

An argument is what the user wants to do next. Without one, the next step is wherever the work stands.

**Start nothing new until the user has compacted, cleared or told you to go on**: no agent, merge, build, commit or fix, even when the next step is obvious. What already runs keeps running. Once the context has been compacted, this skill is done and this rule with it.

## 1. Decide

When the user has already decided to compact, skip the table, and say in one line if `/clear` would do better. Otherwise take the first row that fits:

| The session | Say |
|---|---|
| Is under about 200k tokens, or a few steps from its end (a PR that only waits for its merge) | Carry on: compacting would cost more than it saves |
| Has nothing running, and the next step starts from files (the plan, the TODO, a tracker) | `/clear`, then the command for that step: `/build` on the plan's branch, `/next`, `/implement <task>` |
| Has agents or background commands running, or a next step that needs what was said here | `/compact`. Between 200k and 300k tokens only with a long stretch ahead: a merge and review of several parts, or another stage |

Decide from what you know: read no file and run no check for it.

## 2. Save the State

Where it goes:

- **A plan is being built**: the plan's `## Status` section, right under its `Branch:` line. Rewrite the one that is there: it says how things stand, not what happened.
- **In plan mode**: the plan file, the one file you may edit. Write down what the reading has settled: findings with their evidence, decisions, what was checked and rejected, what is still to be read.
- **Neither**: your reply (step 3). What must outlive the session goes where the project keeps such things, its TODO, its memory or its own notes; before a `/clear` that is everything the next step needs.

What it holds, as far as it applies:

- **Done**: commits, PRs, migrations, and the checks that passed
- **Running**: each agent's part, id, branch and worktree, and what it owes; the step a skill such as `/open-pr` is at
- **To weigh**: reports not acted on yet, with their deviations and open questions
- **Decided**: what the user decided since the plan was approved, and what still waits for their word
- **Next**: the steps in order, each with the command that starts it
- **Found out**: what took work to find and is neither in the plan nor in the code, and the scratch files still needed
- **In force**: requests and limits from this session that still hold
- **After the merge**: TODO lines and memory notes owed

Leave out what the plan, the code or git says already. Never write down a secret: say where it is kept.

## 3. Reply and Stop

1. The verdict in one sentence, with the measured size and the reason.
2. The command alone in a code block. `/compact` takes nothing after it: a hook gives the summary its instructions, so never write a prompt to paste.
3. In at most five lines, what the user should check: the next step, what is running, and the decisions you saved.
4. With neither a plan nor plan mode, the state itself, as a block that opens with the line `Hand-off`. The hook has the summary copy it word for word.

End the turn there.
