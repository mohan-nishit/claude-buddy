#!/usr/bin/env bash
# <xbar.title>Claude Buddy</xbar.title>
# <xbar.desc>What your Claude Code sessions are doing, from Claude Buddy's GET /state.</xbar.desc>
# <xbar.dependencies>curl,jq</xbar.dependencies>
# <swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>
#
# SwiftBar / xbar plugin: copy it into your plugin folder and make it executable. The 10s in the
# name is how often it refreshes.

port=47821
if [ -r "$HOME/.claude-buddy/port" ]; then
  read -r p < "$HOME/.claude-buddy/port" || true
  case $p in ''|*[!0-9]*) ;; *) port=$p ;; esac
fi

if ! state=$(curl -s --max-time 1 "http://127.0.0.1:$port/state"); then
  printf 'Claude | color=gray\n---\nClaude Buddy isn'\''t running\n'
  exit 0
fi

printf '%s' "$state" | jq -r '
  def word: if .state == "attention" and .error then "error"
             elif .state == "attention" then "needs you"
             elif .state == "finished" then "done" else .state end;
  ({state: .top, error} | word) as $top
  | (if .top == "attention" then "red" elif .top == "finished" then "green" else "" end) as $color
  | "Claude: \($top)\(if .waiting > 1 then " (\(.waiting))" else "" end)\(if $color != "" then " | color=\($color)" else "" end)",
    "---",
    if .sessions == [] then "No sessions" else
      (.sessions[] | "\(.project): \(word)\(if .subagents > 0 then ", \(.subagents) subagents" else "" end)")
    end,
    "---",
    "Buddy: \(.buddy // "unknown")",
    "Refresh | refresh=true"'
