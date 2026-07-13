#!/usr/bin/env bash
# caveswarm-tmux.sh — spawn N caveswarm-explorer panes (detached), non-blocking.
# Reuses the detached-tmux + .done sentinel pattern (never tails logs).
#
# The watcher agent owns the poll loop (short repeated `status` calls) — this
# script NEVER blocks. Rationale: an opencode agent turn can't hold a 20-min
# blocking subprocess (KNOWN-ISSUES: EXIT 124 hang).
#
# Usage:
#   caveswarm-tmux.sh spawn  <session> <scratch_dir> <goal> <angle1> [angle2 ...]
#       Spawns one detached tmux window per angle, prints "spawned N session <s>",
#       exits 0 immediately.
#   caveswarm-tmux.sh status <scratch_dir> <n>
#       One-shot sentinel check. Prints "done <k>/<n>". Exit 0 if all done,
#       exit 3 if still pending.
#   caveswarm-tmux.sh reap   <session> <scratch_dir> <n>
#       Kills session (idempotent), prints one "<id> EXIT <code>" line per
#       explorer ("EXIT timeout" if sentinel missing). Exit 0 iff all EXIT 0.
#
# Each angle -> one detached tmux window running:
#   opencode run --agent caveswarm-explorer --dir "$PWD" --auto --format json '<task>'
# writing <scratch>/<id>.findings.md then <scratch>/<id>.done ("EXIT $?").

set -euo pipefail

MODE="${1:-}"; shift || true

case "$MODE" in

spawn)
  SESSION="$1"; SCRATCH="$2"; GOAL="$3"; shift 3
  ANGLES=("$@")
  [ "${#ANGLES[@]}" -ge 1 ] || { echo "caveswarm-tmux: need >=1 angle" >&2; exit 2; }
  mkdir -p "$SCRATCH"
  REPO="$PWD"
  i=0
  for angle in "${ANGLES[@]}"; do
    id="e$i"
    fpath="$SCRATCH/$id.findings.md"
    done="$SCRATCH/$id.done"
    task="goal: ${GOAL}
angle: ${angle}
Write findings to: ${fpath}
When finished write EXIT status to: ${done}
explorer id: ${id}"
    esc=${task//\'/\'\\\'\'}
    cmd="cd '$REPO'; opencode run --agent caveswarm-explorer --dir '$REPO' --auto --format json '$esc' > '$SCRATCH/$id.log' 2>&1; echo \"EXIT \$?\" > '$done'"
    if [ "$i" -eq 0 ]; then
      tmux new-session -d -s "$SESSION" -n "$id" "$cmd"
    else
      tmux new-window -t "$SESSION" -n "$id" "$cmd"
    fi
    i=$((i+1))
  done
  echo "spawned $i session $SESSION"
  ;;

status)
  SCRATCH="$1"; N="$2"
  done_count=$(find "$SCRATCH" -maxdepth 1 -name '*.done' 2>/dev/null | wc -l | tr -d ' ')
  echo "done $done_count/$N"
  [ "$done_count" -ge "$N" ] && exit 0 || exit 3
  ;;

reap)
  SESSION="$1"; SCRATCH="$2"; N="$3"
  tmux kill-session -t "$SESSION" 2>/dev/null || true
  rc=0
  for j in $(seq 0 $((N-1))); do
    d="$SCRATCH/e$j.done"
    if [ -f "$d" ]; then
      line=$(cat "$d")
      echo "e$j $line"
      echo "$line" | grep -q 'EXIT 0' || rc=1
    else
      echo "e$j EXIT timeout"
      rc=1
    fi
  done
  exit "$rc"
  ;;

*)
  echo "caveswarm-tmux: unknown mode '${MODE}' (spawn|status|reap)" >&2
  exit 2
  ;;
esac
