---
name: next
description: Use when the user wants the next TODO item picked up and implemented, or asks what's next without naming a task
user-invocable: true
---

# Next TODO Item

Pick the next item from the TODO and run it through the implement workflow.

## Project Contract

This skill is user-level and runs in any project. Read the TODO path and this project's platform section from the TODO line of the project `CLAUDE.md`. If `CLAUDE.md` names no TODO file, stop and tell the user to add that line.

## 1. Pick

- Read the TODO file, this project's platform section only (stop at the next `##` heading)
- Take the first unchecked `- [ ]` item walking priority order: `P0` → `P1` → `P2` → `P3`
- Within a priority level, take the first unchecked item top-to-bottom
- If the item links a plan or feature spec (for example `agent_docs/features/...`), read that file; it is the task description
- If that file is a tracker (sections of `- [ ]` packages, like `agent_docs/workflow-improvements.md`), the task is the first package with open items in the tracker's **Order** (top to bottom when it names none)
- If this section has no unchecked items, report that and list the top unchecked item from the other platform sections instead, then stop

## 2. Announce

State in one or two sentences which item (and tracker package) was picked and why (priority + position). Do not ask for confirmation; the plan-approval gate in `/implement` is the checkpoint. If the user wanted a different item, they can say so at plan review.

## 3. Implement

Invoke `/implement` with the picked item (and its spec content) as the task; for a tracker package, pass `<package> from <tracker path>`. Follow that workflow exactly, including mandatory plan mode. `/post-merge` prunes the item from the TODO once it ships.
