---
name: autopilot
description: Headless ticket runner. Implements one GitHub issue end to end (plan, self-review gate, implementer, review, PR) with nobody in the loop; `run.sh` in this directory launches it as `claude -p "/autopilot <issue>"`, one fresh session per ticket
user_invocable: true
model: opus
---

# Autopilot

Implement one GitHub issue with nobody watching. `run.sh` next to this file starts a fresh `claude -p "/autopilot <issue>"` per ticket and reads the last line of the result; the issue number is the argument.

## Headless

No one reads this session live. Never call `AskUserQuestion` or `EnterPlanMode`, never wait for approval, and skip the session-start report. Every decision `/implement` would hand to the user is either settled here from the ticket and the code, or ends the run with a `blocked` line (step 7). Phase 1: open the PR, never merge it. The skill pins `model: opus` because a headless run never enters plan mode, so under `opusplan` it would plan, gate and review on Sonnet.

## Project Contract

Same as `/implement`: the integration branch from "PRs target `<branch>`" in the project `CLAUDE.md` (else `development` when it exists, else the remote default), the pre-plan skill list, the build, test and lint commands, and the backend repo if one is named. A missing statement is a `blocked` run naming the line to add.

## 1. Ticket

`gh issue view <N> --json title,body,labels`. The title and body are the task. The branch type follows the ticket: `fix/` for a bug, `feature/` for new behavior, `chore/` or `refactor/` otherwise.

## 2. Research and Plan

Follow `/implement` steps 1 to 3 (understand the task, invoke the single most relevant pre-plan skill, read every file you will change). Write the plan to `~/.claude/plans/autopilot-<repo>-<N>.md` with `/implement` step 4's sections: files to create or modify, data flow, risks and edge cases, test strategy, and the implementer line. `Sonnet, xhigh` unless step 4's `max` rule applies. No Opus and no parallel split: a ticket that needs either is too big for autopilot.

## 3. Gate (replaces plan approval)

Consult the advisor on the plan first, the check a human makes in `/implement`, and fold in what holds up. Answer each under a `## Gate` heading in the plan, then act on it:

- **Done means what?** The ticket states it, or the code makes it unambiguous. Otherwise `blocked: ticket doesn't say what done looks like (<what is open>)`.
- **In scope for autopilot?** No backend work, migration, new dependency, auth, payment or persisted-data-format change, and at most about ten files. Otherwise `blocked: needs a human (<why>)`.
- **Plan matches the code?** Every file to modify was read and exists, and every API the plan names exists.
- **Decisions.** Each choice the user would make at plan review, with the pick and a one-line reason. Pick the smallest change that meets the ticket.

## 4. Implement

Branch off the integration branch as `<type>/<N>-<slug>`. Launch the `implementer` agent (`implementer-max` when the line says max) with the plan path, the branch, the integration branch and the scope, as `/implement` step 5.2. Answer its open questions with `SendMessage` when the ticket or the plan settles them; when the answer is the user's, `blocked: implementer needs a decision: <question>`. A report that stopped on the same error three times is `blocked: <error>`.

## 5. Review

`git diff <integration branch>...HEAD` against the plan and `.claude/rules`. Make small fixes directly and commit them; send larger ones back to the implementer with `SendMessage`. Deviations you keep go in the PR summary.

## 6. Ship

Invoke `/open-pr`. The PR body's first line is `Closes #<N>`, and the body ends with the plan's Gate section under `## Autopilot`, so the morning reviewer sees what was decided alone. Without a project `/open-pr`: run the CLAUDE.md lint, build and test commands, push, and `gh pr create --base <integration branch>` with that body. A step that fails twice is `blocked: <step>: <error>`.

## 7. Last Line

The final message ends with exactly one of:

- `AUTOPILOT: pr <url>`
- `AUTOPILOT: blocked <one-line reason>`

`run.sh` reads it and labels the issue. On `blocked`, leave the branch and its commits for inspection and say where you stopped. Never push to the integration branch, force-push, merge, or edit the TODO, memory, or another run's plan.
