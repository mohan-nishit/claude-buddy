#!/usr/bin/env bash
# tmux status line: what Claude Buddy shows, from GET /state. Prints nothing while every session
# is idle or the app isn't running. Needs curl and jq. In ~/.tmux.conf:
#
#   set -g status-right '#(~/path/to/claude-buddy-status.sh) %H:%M'
#   set -g status-interval 5

port=47821
if [ -r "$HOME/.claude-buddy/port" ]; then
  read -r p < "$HOME/.claude-buddy/port" || true
  case $p in ''|*[!0-9]*) ;; *) port=$p ;; esac
fi

curl -s --max-time 1 "http://127.0.0.1:$port/state" | jq -r '
  (if .waiting > 1 then " (\(.waiting))" else "" end) as $more
  | if .top == "attention" and .error then "#[fg=red]Claude: error in \(.project)\($more)#[default]"
    elif .top == "attention" then "#[fg=red,bold]Claude: needs you in \(.project)\($more)#[default]"
    elif .top == "finished" then "#[fg=green]Claude: done in \(.project)\($more)#[default]"
    elif .top == "working" then "#[fg=yellow]Claude: working\(if .subagents > 0 then " +\(.subagents)" else "" end)#[default]"
    else empty end' 2>/dev/null
