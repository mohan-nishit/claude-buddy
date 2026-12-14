#!/usr/bin/env bash
# SketchyBar plugin: shows what Claude Buddy shows, from GET /state. Needs curl and jq. In sketchybarrc:
#
#   sketchybar --add event claude_buddy_change \
#              --add item claude right \
#              --set claude script="$PLUGIN_DIR/claude-buddy.sh" update_freq=60 \
#              --subscribe claude claude_buddy_change
#
# and start the watcher once (e.g. at the end of sketchybarrc), which listens on GET /events and
# triggers claude_buddy_change on every change, so the item updates right away:
#
#   "$PLUGIN_DIR/claude-buddy.sh" --watch &

port=47821
if [ -r "$HOME/.claude-buddy/port" ]; then
  read -r p < "$HOME/.claude-buddy/port" || true
  case $p in ''|*[!0-9]*) ;; *) port=$p ;; esac
fi
base="http://127.0.0.1:$port"

if [ "${1:-}" = --watch ]; then
  # Reconnects when the app quits or restarts. Keepalive comments (":") are skipped.
  while true; do
    curl -sN "$base/events" | while read -r line; do
      case $line in data:*) sketchybar --trigger claude_buddy_change ;; esac
    done
    sleep 5
  done
fi

state=$(curl -s --max-time 1 "$base/state") || { sketchybar --set "$NAME" drawing=off; exit 0; }

# label, then color (0xAARRGGBB)
read -r color label < <(printf '%s' "$state" | jq -r '
  (if .waiting > 1 then " (\(.waiting))" else "" end) as $more
  | if .top == "attention" and .error then "0xffff5f57 Error: \(.project)\($more)"
    elif .top == "attention" then "0xffff5f57 Needs you: \(.project)\($more)"
    elif .top == "finished" then "0xff28c840 Done: \(.project)\($more)"
    elif .top == "working" then "0xfffebc2e Working\(if .subagents > 0 then " +\(.subagents)" else "" end)"
    else "0xff8e8e93 Idle" end')

sketchybar --set "$NAME" drawing=on label="$label" label.color="$color"
