# bat aliases (Ubuntu ships it as `batcat`)

# `ansi` uses the terminal's ANSI palette, so bat gets GitHub Dark/Light Default
# from Ghostty and follows GNOME's light/dark mode (a named bat theme would pin one).
export BAT_THEME=ansi

if (( $+commands[bat] )); then
    alias cat='bat'
    alias catp='bat --plain'
elif (( $+commands[batcat] )); then
    alias cat='batcat'
    alias catp='batcat --plain'
fi
