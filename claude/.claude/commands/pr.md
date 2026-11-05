---
description: Push the current branch and open a GitHub PR with a summary of its commits
allowed-tools: Bash(git status:*), Bash(git log:*), Bash(git diff:*), Bash(git push:*), Bash(gh pr create:*), Bash(gh pr view:*)
---

Open a pull request for the current branch.

1. Run `git status` and `git log --oneline @{upstream}..HEAD 2>/dev/null || git log --oneline origin/HEAD..HEAD`. If there are uncommitted changes, stop and tell me instead of committing them.
2. If a PR already exists for this branch (`gh pr view`), print its URL and stop.
3. Read `git diff origin/HEAD...HEAD` to understand the change.
4. Push the branch (`git push`; `push.autoSetupRemote` is on).
5. `gh pr create` with a title in conventional-commit style and a body containing: a short **Summary**, a bullet list of **Changes**, and a **Testing** section saying what was actually verified (write "Not tested" if nothing was).

Extra instructions from me, if any: $ARGUMENTS
