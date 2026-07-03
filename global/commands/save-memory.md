Review this session and update your persistent memory files.

## Steps

1. **Find the memory directory**: Look for the auto memory directory path in your system prompt. It will be under `~/.claude/projects/<project-key>/memory/`.

2. **Read current memory**: Read `MEMORY.md` from that directory to see what's already recorded.

3. **Review the session**: Look back through the conversation and identify anything new worth remembering:
   - Architecture decisions or pattern changes
   - New conventions established
   - Bugs encountered and their root causes
   - Gotchas or pitfalls discovered
   - New files, models, or services added
   - Dependency changes
   - Migration progress updates
   - Anything that would save time in a future session

4. **Update MEMORY.md**: If there are meaningful updates, edit the file. Keep it under 200 lines (it's loaded into every system prompt). Be concise — bullet points, not paragraphs.

5. **Create topic files if needed**: For detailed notes that don't fit in MEMORY.md, create separate files in the same memory directory (e.g., `debugging.md`, `migration-log.md`) and link to them from MEMORY.md.

6. **Report**: Tell me what you added, changed, or confirmed is still accurate. If nothing changed, just say so — don't force updates.

## Rules
- Don't remove existing entries unless they're wrong or outdated
- Don't add trivial things (typo fixes, one-off debugging steps)
- Do add things that would trip up a fresh session (gotchas, naming quirks, non-obvious patterns)
- Keep the tone factual and terse
