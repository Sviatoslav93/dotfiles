# Global instructions (all projects)

Tracked in ~/dotfiles (`claude/.claude/CLAUDE.md`); project CLAUDE.md files take precedence.

## Machine
- Ubuntu, zsh, GNOME on Wayland. Clipboard: `wl-copy` / `wl-paste`.
- Debian package names differ: `fd` is `fdfind`, `bat` may be `batcat`.
- Prefer `rg` over grep and `fdfind` over find. `jq`, `gh`, `delta`, `uv`, `docker` are available.
- Node via nvm (default 24), pnpm via corepack. .NET 10 and 11 SDKs in `~/.dotnet` (dotnet-install.sh, not apt).

## Git
- Never bypass commit signing (`--no-gpg-sign`, `-c commit.gpgsign=false`) or hooks (`--no-verify`).
- `pull.rebase=true`; never force-push a shared branch without asking.
- Never commit `.env*`, credentials, or `CLAUDE.local.md`.

## Working style
- For parallel or risky work, use a git worktree rather than switching branches in the main checkout.
