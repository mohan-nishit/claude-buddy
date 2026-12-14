# shellcheck shell=bash disable=SC2034  # the variables set here are used by the scripts that source this
# The status line bridge, shared by install-hooks.sh and uninstall-hooks.sh (after lib-settings.sh).
# Not meant to be run directly.
#
# Claude Code runs one statusLine command. The install points it at the bridge
# (hooks/claude-buddy-statusline.sh, copied to $BUDDY_HOME) and saves the command it replaces,
# byte for byte, in $STATUSLINE_CHAIN (empty when there was none); the bridge runs that command on
# the same input, so your status line looks exactly as before. Only statusLine's "command" changes: padding and anything
# else in it stay. A statusLine that isn't a command is left alone, and so is everything with
# --no-status-line. Uninstalling puts the saved command back, or removes the statusLine the
# install added when there was none.

STATUSLINE_DEST="$BUDDY_HOME/claude-buddy-statusline.sh"
STATUSLINE_CHAIN="$BUDDY_HOME/statusline-chain"
# A statusLine whose command mentions this is the bridge.
STATUSLINE_MARKER='claude-buddy-statusline\.sh'

# jq with the bridge's definitions: sl_command is the statusLine command we'd chain to (or null),
# sl_ours is true when statusLine already runs the bridge. sljq [jq options] <filter> [file]
sljq() {
  local opts=()
  while [[ $# -gt 1 && $1 == -* ]]; do
    case $1 in
      --arg|--rawfile) opts+=("$1" "$2" "$3"); shift 3 ;;
      *) opts+=("$1"); shift ;;
    esac
  done
  jq --arg slcmd "$STATUSLINE_DEST" --arg slmarker "$STATUSLINE_MARKER" "${opts[@]+"${opts[@]}"}" '
    def sl_command: (.statusLine | objects | select(.type == "command") | .command | strings) // null;
    def sl_ours: ((.statusLine | objects | .command | strings) // "") | test($slmarker);
  '"$1" "${@:2}"
}

# Settings JSON on stdin, with the bridge as the statusLine command.
statusline_install_filter() {
  if ! $STATUS_LINE; then cat; return; fi
  sljq '
    if sl_ours then .
    elif .statusLine == null then .statusLine = {type: "command", command: $slcmd}
    elif sl_command != null then .statusLine.command = $slcmd
    else . end'
}

# Settings JSON on stdin, with the saved command back in statusLine (or the statusLine removed).
statusline_uninstall_filter() {
  if [[ -s $STATUSLINE_CHAIN ]]; then
    sljq --rawfile chain "$STATUSLINE_CHAIN" 'if sl_ours then .statusLine.command = $chain else . end'
  else
    sljq 'if sl_ours then del(.statusLine) else . end'
  fi
}

# Before writing <candidate>: when it newly runs the bridge, saves the command it replaces, or an
# empty file when there was no status line. Run only when applying.
statusline_save_chain() { # statusline_save_chain <candidate>
  local now="$WORK/statusline-now.json"
  current_settings > "$now"
  sljq -e 'sl_ours' "$now" >/dev/null && return 0
  sljq -e 'sl_ours' "$1" >/dev/null || return 0
  mkdir -p "$BUDDY_HOME"
  if sljq -e 'sl_command != null' "$now" >/dev/null; then
    sljq -j 'sl_command' "$now" > "$STATUSLINE_CHAIN.tmp"
    mv "$STATUSLINE_CHAIN.tmp" "$STATUSLINE_CHAIN"
    echo "Your status line command, which the bridge runs: $STATUSLINE_CHAIN"
  else
    : > "$STATUSLINE_CHAIN"   # empty: there was none, so uninstalling removes the statusLine
  fi
}

# Tells the user when uninstalling can't put their status line back, before the diff.
statusline_warn_unsaved() {
  if [[ -s $SETTINGS ]] && [[ ! -e $STATUSLINE_CHAIN ]] && sljq -e 'sl_ours' "$SETTINGS" >/dev/null; then
    echo "No saved status line command in $STATUSLINE_CHAIN, so the statusLine is removed."
    echo "If you had one of your own, it's in the backup install-hooks.sh made (settings.json.claude-buddy-backup-…)."
    echo
  fi
}

statusline_copy() {
  mkdir -p "$BUDDY_HOME"
  cp "$ROOT/hooks/claude-buddy-statusline.sh" "$STATUSLINE_DEST"
  chmod 755 "$STATUSLINE_DEST"
  echo "Status line bridge: $STATUSLINE_DEST"
}

statusline_remove() {
  local file
  for file in "$STATUSLINE_DEST" "$STATUSLINE_CHAIN"; do
    if [[ -e $file ]]; then
      rm "$file"
      echo "Removed: $file"
    fi
  done
}
