---
name: next
description: Use when the user wants the next TODO item picked up and implemented, or asks what's next without naming a task
user_invocable: true
---

# Next TODO Item

Pick the next item from the shared TODO and run it through the implement workflow.

## 1. Pick

- Read `{{TODO_PATH}}` — **this project's platform section only** (stop at the next `## <Platform>` heading)
- Take the first unchecked `- [ ]` item walking priority order: `P0` → `P1` → `P2` → `P3`
- Within a priority level, take the first unchecked item top-to-bottom
- If the item links to a plan or feature spec (`agent_docs/plans/...` or `agent_docs/features/...`), read that file — it is the task description
- If this project's section has no unchecked items, report that and list the top unchecked item from the other platform sections instead, then stop

## 2. Announce

State in one or two sentences which item was picked and why (priority + position). Do not ask for confirmation — the plan-approval gate in `/implement` is the checkpoint. If the user wanted a different item, they can say so at plan review.

## 3. Implement

Invoke `/implement` with the picked item (and its spec/plan content) as the task. Follow that workflow exactly — including mandatory plan mode.

## 4. After Merge

When the item ships (post `/merge-it` or `/post-merge`), mark it `- [x]` in `{{TODO_PATH}}` with a one-line completion note, matching the existing checked-item style.
