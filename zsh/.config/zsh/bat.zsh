# bat aliases (Ubuntu ships it as `batcat`)

# bat ships no Kanagawa theme; `ansi` uses the terminal's ANSI palette, so it
# gets Kanagawa Dragon/Lotus from Ghostty and follows GNOME's light/dark mode.
export BAT_THEME=ansi

if (( $+commands[bat] )); then
    alias cat='bat'
    alias catp='bat --plain'
elif (( $+commands[batcat] )); then
    alias cat='batcat'
    alias catp='batcat --plain'
fi
