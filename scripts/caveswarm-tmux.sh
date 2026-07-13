#!/usr/bin/env bash
# caveswarm-tmux.sh — spawn N caveswarm-explorer panes (detached) and wait on .done sentinels.
# Reuses the detached-tmux + .done sentinel pattern (never tails logs).
#
# Usage:
#   caveswarm-tmux.sh <session> <scratch_dir> <goal> <angle1> [angle2 ...]
#
# Each angle -> one detached tmux window running:
#   opencode run --agent caveswarm-explorer --dir "$PWD" --auto --format json '<per-explorer task>'
# writing <scratch>/<id>.findings.md then <scratch>/<id>.done ("EXIT $?").
#
# Prints one line per explorer: "<id> EXIT <code>" once all done (or on poll-cap timeout).
# Exit 0 if every explorer wrote EXIT 0; 1 otherwise.

set -euo pipefail

SESSION="$1"; SCRATCH="$2"; GOAL="$3"; shift 3
ANGLES=("$@")
[ "${#ANGLES[@]}" -ge 1 ] || { echo "caveswarm-tmux: need >=1 angle" >&2; exit 2; }

mkdir -p "$SCRATCH"
REPO="$PWD"

# --- spawn one detached window per angle ---
i=0
for angle in "${ANGLES[@]}"; do
  id="e$i"
  fpath="$SCRATCH/$id.findings.md"
  done="$SCRATCH/$id.done"
  # Explorer task: the goal + its assigned angle + where to write. Single-quoted for opencode.
  task="goal: ${GOAL}
angle: ${angle}
Write findings to: ${fpath}
When finished write EXIT status to: ${done}
explorer id: ${id}"
  # esc single quotes for the inner single-quoted opencode arg
  esc=${task//\'/\'\\\'\'}
  cmd="cd '$REPO'; opencode run --agent caveswarm-explorer --dir '$REPO' --auto --format json '$esc' > '$SCRATCH/$id.log' 2>&1; echo \"EXIT \$?\" > '$done'"
  if [ "$i" -eq 0 ]; then
    tmux new-session -d -s "$SESSION" -n "$id" "$cmd"
  else
    tmux new-window -t "$SESSION" -n "$id" "$cmd"
  fi
  i=$((i+1))
done

# --- poll sentinels: 30s interval, ~40-poll cap (20 min) ---
n=${#ANGLES[@]}
cap=40
poll=0
while [ "$poll" -lt "$cap" ]; do
  done_count=$(find "$SCRATCH" -maxdepth 1 -name '*.done' 2>/dev/null | wc -l)
  [ "$done_count" -ge "$n" ] && break
  sleep 30
  poll=$((poll+1))
done

# --- teardown session (idempotent) ---
tmux kill-session -t "$SESSION" 2>/dev/null || true

# --- report + exit code ---
rc=0
for j in $(seq 0 $((n-1))); do
  d="$SCRATCH/e$j.done"
  if [ -f "$d" ]; then
    line=$(cat "$d")
    echo "e$j $line"
    echo "$line" | grep -q 'EXIT 0' || rc=1
  else
    echo "e$j EXIT timeout"   # sentinel never written within cap
    rc=1
  fi
done
exit "$rc"
