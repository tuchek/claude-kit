---
name: add-todo
description: Add a task to the shared TODO with priority and section placement
argument-hint: [task description] [priority]
---

Add a task to the shared TODO at `{{TODO_PATH}}` (single source of truth across repos).

## Arguments

The user provides a task description and optionally a priority, platform, and section. Parse all from `$ARGUMENTS`.

## Rules

1. **Determine platform** from context:

   [kit: adjust the platform → section mapping to this workspace's repos; single-repo projects can drop platform sections entirely]

   - Default to the section matching the repo you are working in (e.g. `## iOS`, `## Web`, `## Android`, `## Backend`)
   - If user specifies a platform, use that instead

2. **Determine priority** from user input:
   - If they say "blocker" / "critical" / "P0" → `P0`
   - If they say "should have" / "important" / "P1" → `P1`
   - If they say "nice to have" / "P2" → `P2`
   - If they say "future" / "v2" / "P3" → `P3`
   - If no priority given → ask which priority tier (P0/P1/P2/P3)
   - **Exception**: when invoked from another skill or workflow (e.g. `/open-pr` tracking a skipped audit finding), do NOT ask — default to `P2` and state the assumption in the confirmation

3. **Every item MUST be under a `####` subsection** within the platform's priority heading — no loose items. If the task fits an existing subsection, place it there. If not, create a new `####` subsection with a short descriptive name.

4. **Format** — match existing style: `- [ ] Short description — context if needed`

5. **Read** `{{TODO_PATH}}` first, then **Edit** to insert the new item in the correct platform + priority + section.

6. **Confirm** — print the added line and where it was placed (platform + priority + section).

7. Do NOT commit — the user will commit when ready.
