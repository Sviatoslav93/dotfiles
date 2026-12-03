# Enable fzf key bindings and completion

if command -v fzf >/dev/null 2>&1; then
    # Use the terminal's 16 ANSI colours instead of fzf's built-in 256-colour
    # dark scheme, so fzf (and fzf-tab) follow Ghostty's light/dark theme.
    export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }--color=16"
    eval "$(fzf --zsh)"
fi
