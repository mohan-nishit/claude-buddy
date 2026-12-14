#!/usr/bin/env bash
# Sends fake Claude Code hook events to Claude Buddy, so you can see every state without Claude Code.
# Events go through the real hook script (hooks/claude-buddy-hook.sh), exactly as Claude Code sends them.
#
#   scripts/fake-events.sh demo                 walk one session through every state
#   scripts/fake-events.sh multi                three sessions at once (badge + priority)
#   scripts/fake-events.sh parallel [project]   four subagents start, then stop one by one (mini clones)
#   scripts/fake-events.sh background [project] two subagents outlive the turn, then finish after "Done!"
#   scripts/fake-events.sh branches             two sessions in one repository, on different branches
#   scripts/fake-events.sh limit [project]      a usage limit: "Limit · back at …", then it lifts by itself
#   scripts/fake-events.sh long-tool [project]  a Bash call that runs for a while ("Running Bash · 1m")
#   scripts/fake-events.sh todos [project]      a todo list ticked off item by item ("3/5" in the list)
#   scripts/fake-events.sh usage [project]      context filling up and cost rising (status line bridge)
#   scripts/fake-events.sh context [project] [percent] [cost]  one status line refresh (default 85, 2.40)
#   scripts/fake-events.sh job                  a buddy-run job that works for 8 s, then fails
#   scripts/fake-events.sh <command> [project]  send a single event
#
# Commands: start, working, attention, approve, fail, finished, waiting, error, end, clear, status,
#           agent-start, agent-stop, compact, compacted, resume, limited, unlimited, tool-start, tool-end
#   limited = StopFailure on a usage limit (rate_limit); unlimited = the limit lifting (quota_auto_resume_fired)
#   tool-start/tool-end = a Bash call starting (PreToolUse) and finishing (PostToolUse)
#   attention = permission prompt for Bash; approve = that Bash call finishing (PostToolUse);
#   fail = that Bash call approved but failing (PostToolUseFailure)
#   agent-start/agent-stop [project] [id] = a subagent starting/finishing (id defaults to "agent-1")
#   compact = PreCompact ("Compacting…"); compacted = PostCompact; resume = SessionStart (resume)
# [project] defaults to "demo-app"; each project name is its own fake session.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT/hooks/claude-buddy-hook.sh"
PORT=$(cat "$HOME/.claude-buddy/port" 2>/dev/null || echo 47821)
BASE="http://127.0.0.1:$PORT"

# The hook is silent by design, so check the app is up first to give a useful error.
if ! curl -s --max-time 2 "$BASE/health" >/dev/null; then
  echo "Claude Buddy isn't reachable on port $PORT. Is it running? (scripts/build.sh --run)" >&2
  exit 1
fi

# Where fake sessions run; `branches` points it at a folder with a fake .git, for the hook to read.
CWD=${CWD:-}

send() { # send <hook_event_name> <project> [extra json fields]
  local event=$1 project=$2 extra=${3:-}
  printf '{"hook_event_name":"%s","session_id":"fake-%s","cwd":"%s"%s}' \
    "$event" "$project" "${CWD:-$HOME/projects/$project}" "${extra:+,$extra}" | "$HOOK"
  sleep 0.15   # the hook posts in the background; keep events in order
  echo "→ $event ($project)"
}

single() { # single <command> <project> [agent id]
  case $1 in
    start)     send SessionStart "$2" '"source":"startup"' ;;
    working)   send UserPromptSubmit "$2" '"prompt":"refactor the parser"' ;;
    finished)  send Stop "$2" ;;
    attention) send PermissionRequest "$2" '"tool_name":"Bash","tool_input":{"command":"rm -rf build"}'
               send Notification "$2" '"notification_type":"permission_prompt","message":"Claude needs your permission to use Bash"' ;;
    approve)   send PostToolUse "$2" '"tool_name":"Bash","tool_response":{"stdout":""}' ;;
    fail)      send PostToolUseFailure "$2" '"tool_name":"Bash","error":"Exit code 1","is_interrupt":false' ;;
    compact)   send PreCompact "$2" '"trigger":"auto","custom_instructions":null' ;;
    compacted) send PostCompact "$2" '"trigger":"auto","compact_summary":"…"'
               send SessionStart "$2" '"source":"compact"' ;;
    resume)    send SessionStart "$2" '"source":"resume"' ;;
    waiting)   send Notification "$2" '"notification_type":"idle_prompt","message":"Claude is waiting for your input"' ;;
    error)     send StopFailure "$2" '"error":"server_error","last_assistant_message":"API Error: 500"' ;;
    limited)   send StopFailure "$2" "\"error\":\"rate_limit\",\"last_assistant_message\":\"You've hit your session limit · resets $(date -v+2H '+%-I%p' | tr 'APM' 'apm')\"" ;;
    unlimited) send Notification "$2" '"notification_type":"quota_auto_resume_fired","message":"Continuing"' ;;
    tool-start) send PreToolUse "$2" '"tool_name":"Bash","tool_use_id":"toolu_fake1","tool_input":{"command":"npm test"}' ;;
    tool-end)  send PostToolUse "$2" '"tool_name":"Bash","tool_use_id":"toolu_fake1","tool_response":{"stdout":""}' ;;
    end)       send SessionEnd "$2" '"reason":"other"' ;;
    agent-start) send SubagentStart "$2" "\"agent_id\":\"${3:-agent-1}\",\"agent_type\":\"Explore\"" ;;
    agent-stop)  send SubagentStop "$2" "\"agent_id\":\"${3:-agent-1}\",\"agent_type\":\"Explore\",\"last_assistant_message\":\"done\"" ;;
    *) echo "unknown command: $1" >&2; exit 2 ;;
  esac
}

# statusline <project> <percent> <cost>: a status line refresh, through the real status line bridge
# (hooks/claude-buddy-statusline.sh). It runs from a scratch home holding only the port, so your own
# status line command isn't run, and without TMPDIR, so every refresh is sent (none is skipped as
# already sent by an earlier run).
statusline() {
  [[ -n ${STATUS_HOME:-} ]] || {
    STATUS_HOME=$(mktemp -d "${TMPDIR:-/tmp}/claude-buddy-fake.XXXXXX")
    trap 'rm -rf "$STATUS_HOME"' EXIT
    echo "$PORT" > "$STATUS_HOME/port"
  }
  printf '{"session_id":"fake-%s","cwd":"%s","model":{"display_name":"Opus"},"cost":{"total_cost_usd":%s},"context_window":{"used_percentage":%s}}' \
    "$1" "${CWD:-$HOME/projects/$1}" "$3" "$2" |
    CLAUDE_BUDDY_HOME=$STATUS_HOME TMPDIR='' "$ROOT/hooks/claude-buddy-statusline.sh" >/dev/null
  sleep 0.15   # the bridge posts in the background
  echo "→ status line: $2% context, \$$3 ($1)"
}

pause() { echo "   …$1"; sleep "$2"; }

cmd=${1:-demo}
project=${2:-demo-app}
agent=${3:-agent-1}

case $cmd in
  demo)
    single start "$project";     pause "idle: sleepy, occasional z" 6
    single working "$project";   pause "working: focused, typing dots" 6
    single finished "$project";  pause "finished: celebration, then 'Done!'" 6
    single working "$project";   pause "working again" 3
    single attention "$project"; pause "needs attention: waving, 'Need you! · Bash'" 7
    single approve "$project";   pause "approved in the terminal: working again" 3
    single compact "$project";   pause "compacting: a quiet 'Compacting…' bubble" 4
    single compacted "$project"; pause "compacted: working again" 3
    single error "$project";     pause "error: 'Oops!'" 6
    single end "$project";       echo "done: session ended, back to idle"
    ;;
  multi)
    single working alpha;        pause "alpha working" 3
    single working beta;         single working gamma; pause "three working" 3
    single finished beta;        pause "beta done (badge 1)" 4
    single attention gamma;      pause "gamma needs you, outranks beta (badge 2)" 6
    echo "Click the buddy to acknowledge the top session; run '$0 clear' to reset."
    ;;
  parallel)
    single start "$project"      # revives the session if `clear` just ended it
    single working "$project";   pause "working" 2
    for i in 1 2 3 4; do
      single agent-start "$project" "agent-$i"; pause "subagent $i pops out" 0.8
    done
    pause "three minis and '+1'" 4
    for i in 2 4 1 3; do
      single agent-stop "$project" "agent-$i"; pause "subagent $i hops back in" 1.5
    done
    single finished "$project";  echo "done: celebration as usual"
    ;;
  background)
    single start "$project"
    single working "$project";   pause "working" 2
    for i in 1 2 3; do
      single agent-start "$project" "agent-$i"; pause "subagent $i pops out" 0.8
    done
    single agent-stop "$project" agent-1; pause "subagent 1 (foreground) hops back in" 1.5
    single finished "$project";  pause "'Done!': minis 2 and 3 stay out, swaying under a spinner" 6
    single agent-stop "$project" agent-2; pause "background subagent 2 hops back in" 2
    single agent-stop "$project" agent-3; echo "done: the last background subagent hops back in"
    ;;
  branches)
    # A repository on "main" and a worktree of it on "fix/login", both folders named "shop".
    repo=$(mktemp -d "${TMPDIR:-/tmp}/claude-buddy-fake.XXXXXX")
    mkdir -p "$repo/shop/.git/worktrees/shop" "$repo/worktrees/shop"
    echo 'ref: refs/heads/main' > "$repo/shop/.git/HEAD"
    echo 'ref: refs/heads/fix/login' > "$repo/shop/.git/worktrees/shop/HEAD"
    echo "gitdir: $repo/shop/.git/worktrees/shop" > "$repo/worktrees/shop/.git"
    CWD=$repo/shop single working shop-main
    CWD=$repo/worktrees/shop single working shop-fix
    CWD=$repo/shop single working shop-main-2
    pause "three 'shop' sessions: · main (1), · main (2), · fix/login" 6
    CWD=$repo/worktrees/shop single attention shop-fix
    pause "'Need you! · Bash' for shop · fix/login" 6
    for p in shop-main shop-fix shop-main-2; do single end "$p" >/dev/null; done
    rm -rf "$repo"
    echo "done: sessions ended"
    ;;
  limit)
    single start "$project"
    single working "$project";   pause "working" 3
    single limited "$project";   pause "usage limit: dozing under 'Limit · back at …' (not 'Oops!')" 8
    single unlimited "$project"; pause "the limit lifted and Claude Code continued: working" 3
    single finished "$project";  echo "done"
    ;;
  long-tool)
    single start "$project"
    single working "$project"
    single tool-start "$project"; pause "Bash running; hover the buddy: 'Working', then 'Running Bash · <1m' after 30 s" 40
    single tool-end "$project";   pause "Bash finished: 'Working · 1m' again" 3
    single finished "$project";   echo "done"
    ;;
  todos)
    single start "$project"
    single working "$project"
    for done in 0 1 2 3 4 5; do
      todos=''
      for i in 1 2 3 4 5; do
        status=pending; (( i <= done )) && status=completed; (( i == done + 1 )) && status=in_progress
        todos+="${todos:+,}{\"content\":\"Step $i\",\"status\":\"$status\",\"activeForm\":\"Doing step $i\"}"
      done
      send PostToolUse "$project" "\"tool_name\":\"TodoWrite\",\"tool_input\":{\"todos\":[$todos]}"
      pause "hover the buddy: $done/5 in the session list" 2
    done
    single finished "$project";  echo "done: 'Done · 5/5'"
    ;;
  usage)
    single start "$project"
    single working "$project"
    statusline "$project" 35 0.42; pause "hover the buddy: its row says '35% · \$0.42'" 4
    statusline "$project" 68 1.85; pause "filling up" 3
    statusline "$project" 84 3.10; pause "past 80%: a context gauge at the buddy's top left" 5
    statusline "$project" 96 5.60; pause "96%: the gauge turns red; past a \$5 cap (Settings › Alerts › Cost) a '\$' coin too" 6
    single finished "$project";   pause "'Done!': the gauge gives way, the coin stays" 5
    single working "$project"
    statusline "$project" 22 5.70; echo "done: compacted, the context is back down"
    ;;
  context)
    statusline "$project" "${3:-85}" "${4:-2.40}"
    ;;
  job)
    # A real buddy-run, so the job carries this terminal and folder like any other.
    echo "→ buddy-run --name \"make test\": working after 3 s, then 'Oops!' (exit 2)"
    "$ROOT/scripts/buddy-run" --name "make test" sh -c 'sleep 8; exit 2' || true
    echo "done: click the job to jump back here; once seen, it leaves the list"
    ;;
  status)
    curl -s "$BASE/sessions"; echo
    ;;
  clear)
    for p in demo-app alpha beta gamma "$project"; do single end "$p" >/dev/null; done
    echo "cleared fake sessions"
    ;;
  *)
    single "$cmd" "$project" "$agent"
    ;;
esac
