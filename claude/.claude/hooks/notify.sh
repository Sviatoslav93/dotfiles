#!/bin/bash
# Desktop notification for Claude Code hooks (wired in settings.json):
#   Notification: Claude needs input (permission prompt, idle prompt, ...)
#   Stop:         Claude finished its turn
# Hook input JSON: https://code.claude.com/docs/en/hooks
command -v notify-send >/dev/null || exit 0

input=$(cat)
event=$(jq -r '.hook_event_name // ""' <<<"$input")
project=$(jq -r '.cwd // "" | split("/") | last' <<<"$input")

case "$event" in
    Notification)
        body=$(jq -r '.message // "Claude needs your attention"' <<<"$input")
        urgency=critical
        ;;
    Stop)
        body="Finished"
        urgency=normal
        ;;
    *) exit 0 ;;
esac

notify-send --app-name="Claude Code" --urgency="$urgency" --icon=dialog-information \
    "Claude Code${project:+ · $project}" "$body"
exit 0
