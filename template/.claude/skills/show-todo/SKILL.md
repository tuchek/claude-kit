---
name: show-todo
description: Open the shared TODO in Sublime Text without printing its contents
---

Open the shared TODO in Sublime Text. The path starts at the main checkout's root (`--git-common-dir`), so the command works from a subdirectory and from a worktree under `.claude/worktrees/`:

```bash
open -a "Sublime Text" "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/{{TODO_PATH}}"
```

Do not read or display the file contents, just run the command above.
