#!/usr/bin/env bash
# Runs Claude Code with Claude Buddy's hooks loaded for this session only (via --settings),
# without touching ~/.claude/settings.json. Extra arguments are passed through to claude.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT/hooks/claude-buddy-hook.sh"

settings=$(jq -n --arg cmd "$HOOK" --rawfile events "$ROOT/hooks/events.txt" '
  {hooks: ($events | split("\n") | map(select(length > 0))
           | map({key: ., value: [{hooks: [{type: "command", command: $cmd, timeout: 5}]}]})
           | from_entries)}')

exec claude --settings "$settings" "$@"
