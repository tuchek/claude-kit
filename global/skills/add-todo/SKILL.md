---
name: add-todo
description: Add a task to the shared TODO with priority and section placement
argument-hint: [task description] [priority]
user-invocable: true
---

Add a task to the project's TODO file.

## Project Contract

This skill is user-level and runs in any project. The TODO path and this project's platform section come from the TODO line of the project `CLAUDE.md` (for Pulse repos: `../TODO.md`, shared across all repos, one `##` section per platform). If `CLAUDE.md` names no TODO file, stop and tell the user to add that line.

## Arguments

The user provides a task description and optionally a priority, platform, and section. Parse all from `$ARGUMENTS`.

## Rules

1. **Determine platform**: default to this project's section from `CLAUDE.md`; if the user names another platform, use that.

2. **Determine priority** from user input:
   - "blocker" / "critical" / "P0" → `P0`
   - "should have" / "important" / "P1" → `P1`
   - "nice to have" / "P2" → `P2`
   - "future" / "v2" / "P3" → `P3`
   - If no priority given → ask which priority tier (P0/P1/P2/P3)
   - **Exception**: when invoked from another skill or workflow (e.g. `/open-pr` tracking a skipped audit finding), do NOT ask; default to `P2` and state the assumption in the confirmation

3. **Every item MUST be under a `####` subsection** within the platform's priority heading; no loose items. If the task fits an existing subsection, place it there. If not, create a new `####` subsection with a short descriptive name.

4. **Format**: match existing style: `- [ ] Short description — context if needed`

5. **Read** the TODO file first, then **Edit** to insert the new item in the correct platform + priority + section.

6. **Confirm**: print the added line and where it was placed (platform + priority + section).

7. Do NOT commit; the user commits when ready (the shared Pulse TODO lives outside every repo).
