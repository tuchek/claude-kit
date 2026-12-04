---
name: show-todo
description: Open the shared TODO in Sublime Text without printing its contents
---

Open the shared TODO in Sublime Text. The path starts at the folder holding the shared `.git` (`--git-common-dir`), which is the main checkout's root, so the command works from a subdirectory and from a worktree under `.claude/worktrees/`. Outside a git checkout it stops with git's error instead of opening a wrong path:

```bash
git_dir="$(git rev-parse --path-format=absolute --git-common-dir)" && open -a "Sublime Text" "$(dirname "$git_dir")/{{TODO_PATH}}"
```

Do not read or display the file contents, just run the command above.
