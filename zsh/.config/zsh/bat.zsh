# bat aliases (Ubuntu ships it as `batcat`)

# bat picks a dark/light theme from the terminal background (--theme=auto, the
# default); match the light one to the GitHub Light terminal theme. bat ships no
# GitHub dark theme, so dark keeps its default.
export BAT_THEME_LIGHT=GitHub

if (( $+commands[bat] )); then
    alias cat='bat'
    alias catp='bat --plain'
elif (( $+commands[batcat] )); then
    alias cat='batcat'
    alias catp='batcat --plain'
fi
