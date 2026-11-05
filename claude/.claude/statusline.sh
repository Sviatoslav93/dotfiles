#!/bin/bash
# Claude Code status line. Input JSON schema:
# https://code.claude.com/docs/en/statusline
input=$(cat)

# One jq call. Fields are joined with \x1f (unit separator), not tabs: read
# treats tab as whitespace and would collapse empty fields, shifting the rest.
IFS=$'\x1f' read -r MODEL DIR SESSION_ID CTX_PCT COST RATE_PCT RATE_RESET < <(
    echo "$input" | jq -r '[
        .model.display_name // "",
        .workspace.current_dir // .cwd // "",
        .session_id // "",
        .context_window.used_percentage // "",
        .cost.total_cost_usd // "",
        .rate_limits.five_hour.used_percentage // "",
        .rate_limits.five_hour.resets_at // ""
    ] | map(tostring) | join("\u001f")'
)

find /tmp -maxdepth 1 -name 'statusline-git-cache-*' -mmin +1440 -delete 2>/dev/null

CACHE_FILE="/tmp/statusline-git-cache-$SESSION_ID"
CACHE_MAX_AGE=5  # seconds

cache_is_stale() {
    [ ! -f "$CACHE_FILE" ] || \
    # stat -c %Y (Linux) or stat -f %m (macOS) prints the file's last-modified
    # time. The Linux form must run first: on Linux, the macOS form prints a
    # filesystem report to stdout before failing, and that output would be
    # captured by the command substitution and break the arithmetic.
    [ $(($(date +%s) - $(stat -c %Y "$CACHE_FILE" 2>/dev/null || stat -f %m "$CACHE_FILE" 2>/dev/null || echo 0))) -gt $CACHE_MAX_AGE ]
}

if cache_is_stale; then
    if git -C "$DIR" rev-parse --git-dir > /dev/null 2>&1; then
        BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
        STAGED=$(git -C "$DIR" diff --cached --numstat 2>/dev/null | wc -l | tr -d ' ')
        MODIFIED=$(git -C "$DIR" diff --numstat 2>/dev/null | wc -l | tr -d ' ')
        echo "$BRANCH|$STAGED|$MODIFIED" > "$CACHE_FILE"
    else
        echo "||" > "$CACHE_FILE"
    fi
fi

IFS='|' read -r BRANCH STAGED MODIFIED < "$CACHE_FILE"

if [ -n "$BRANCH" ]; then
    LINE="[$MODEL] 📁 ${DIR##*/} | 🌿 $BRANCH staged:$STAGED modified:$MODIFIED"
else
    LINE="[$MODEL] 📁 ${DIR##*/}"
fi

# Context window fill (input tokens / window size). Null early in a session.
[ -n "$CTX_PCT" ] && LINE="$LINE | ctx: $(printf '%.0f' "$CTX_PCT")%"

# Client-side cost estimate at list price; resets on /clear
[ -n "$COST" ] && LINE="$LINE | \$$(printf '%.2f' "$COST")"

# Five-hour rate limit: only on claude.ai plans, after the first response
if [ -n "$RATE_PCT" ] && [ -n "$RATE_RESET" ]; then
    RESET_TIME=$(date -d "@$RATE_RESET" +"%-I:%M%p" | tr 'A-Z' 'a-z')
    LINE="$LINE | $(printf '%.0f' "$RATE_PCT")% | resets: $RESET_TIME"
fi

echo "$LINE"
