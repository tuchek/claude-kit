---
name: show-todo
description: Open the shared TODO in Sublime Text without printing its contents
---

Open the shared TODO in Sublime Text. This skill is user-level and runs in any project. The path comes from the TODO line of the project `CLAUDE.md` ("lives at `<path>`"), as `/add-todo` and `/next` read it. If `CLAUDE.md` names no TODO file, say so, tell the user to add that line, and stop.

The path is relative to the repo root, and the command starts it at the folder holding the shared `.git` (`--git-common-dir`), which is the main checkout's root, so it works from a subdirectory and from a worktree under `.claude/worktrees/`. Outside a git checkout it stops with git's error instead of opening a wrong path. Replace `<TODO path>` with the path from `CLAUDE.md`. The command opens the file with `open -a "Sublime Text"` and falls back to `open -t` (the default text editor) when that fails:

```bash
git_dir="$(git rev-parse --path-format=absolute --git-common-dir)" && { todo="$(dirname "$git_dir")/<TODO path>"; open -a "Sublime Text" "$todo" || open -t "$todo"; }
```

Do not read or display the file contents, just run the command above.
