---
name: merge
description: Bring a finished feature branch into next. Use when a builder reports that it's done.
---
1. Read the report and the diff (`git diff next...team/<name>`). Check that every entry point it names exists.
2. `git checkout next && git cherry-pick next..team/<name>`. The merge drivers join wording and JSON by key. For any other
   conflict, read both sides. Don't take one side whole.
3. `kit/lane quick`. If it's red for 30 minutes, back the change out.
4. Every third merge, and always before a release: `kit/lane check`.
5. Look for two ways to do the same thing. Agents working apart each add their own button.
6. Add one line to docs/STATE.md, which is never committed: what was merged, the commit, and what nobody has checked. Tap those yourself.
7. Give the same agent its next task: its worktree is already warm.
