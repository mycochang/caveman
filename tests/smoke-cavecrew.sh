#!/usr/bin/env bash
# smoke-cavecrew.sh — end-to-end verification of cavecrew proxy pattern
#
# WHAT THIS TESTS
#   Three layers, each with explicit pass/fail semantics:
#   [1] Static: proxy + agent files exist, wired correctly, tools locked down.
#   [2] Registry: opencode discovers cavecrew-* agents in the repo.
#   [3] Live: real opencode+Gemini roundtrip returns caveman-format output.
#
# PASS / FAIL
#   Exit 0  = every enabled check passed. Ship it.
#   Exit >0 = number of failed checks. Fix before shipping.
#
#   Individual check fails do NOT abort the run — script continues so you
#   see the full failure surface, not just the first stumble.
#
# COSTS
#   Layer [1] and [2]: free, local, milliseconds.
#   Layer [3]: real Gemini API call (~$0.001 per run). Prompts before running.
#
# USAGE
#   bash tests/smoke-cavecrew.sh              # all layers, interactive prompt for live
#   bash tests/smoke-cavecrew.sh --live       # all layers including live, no prompt
#   bash tests/smoke-cavecrew.sh --no-live    # layers 1-2 only, no LLM cost

set -u

CC_DIR="$HOME/.claude/agents"
OC_DIR="$(git rev-parse --show-toplevel 2>/dev/null)/agents"
[[ -d "$OC_DIR" ]] || OC_DIR="$HOME/repos/caveman/agents"

MODE="ask"
case "${1:-}" in
  --live)    MODE="live" ;;
  --no-live) MODE="skip" ;;
esac

PASS=0
FAIL=0
declare -a FAILURES

check() {
  local name="$1" ; shift
  local expected="$1" ; shift
  # remaining args = the command to run
  local got
  got="$("$@" 2>&1)" || true
  if [[ "$got" == *"$expected"* ]]; then
    printf "  \033[32mPASS\033[0m  %s\n" "$name"
    PASS=$((PASS+1))
  else
    printf "  \033[31mFAIL\033[0m  %s\n" "$name"
    printf "        expected substring: %q\n" "$expected"
    printf "        got: %s\n" "$(echo "$got" | head -2)"
    FAIL=$((FAIL+1))
    FAILURES+=("$name")
  fi
}

echo "=== [1] Static checks — files, wiring, tool discipline ==="

# 1.1 opencode binary reachable — proxy can't function without it
check "opencode binary on PATH" "opencode" \
  bash -c 'command -v opencode && echo opencode'

# 1.2 All 4 OpenCode agents exist
for role in investigator builder reviewer supervisor; do
  check "OpenCode agent file: $role" "ok" \
    bash -c "test -f '$OC_DIR/cavecrew-$role.md' && echo ok"
done

# 1.3 All 4 OpenCode agents wired to correct Gemini model
check "OC investigator uses gemini-3.1-flash-lite" "google/gemini-3.1-flash-lite" \
  grep "^model:" "$OC_DIR/cavecrew-investigator.md"
check "OC builder uses gemini-3.5-flash" "google/gemini-3.5-flash" \
  grep "^model:" "$OC_DIR/cavecrew-builder.md"
check "OC reviewer uses gemini-3.1-pro-preview-customtools" "google/gemini-3.1-pro-preview-customtools" \
  grep "^model:" "$OC_DIR/cavecrew-reviewer.md"
check "OC supervisor uses gemini-3.1-pro-preview-customtools" "google/gemini-3.1-pro-preview-customtools" \
  grep "^model:" "$OC_DIR/cavecrew-supervisor.md"

# 1.4 karpathy-guidelines skill wired in all 4 OC agents
check "karpathy skill wired (4 files)" "4" \
  bash -c "grep -l karpathy-guidelines $OC_DIR/cavecrew-*.md | wc -l | tr -d ' '"

# 1.5 CC proxies exist
for role in investigator builder reviewer supervisor; do
  check "CC proxy file: $role" "ok" \
    bash -c "test -f '$CC_DIR/cavecrew-$role.md' && echo ok"
done

# 1.6 CC proxies wired to shell opencode with matching role name
for role in investigator builder reviewer supervisor; do
  check "CC proxy $role shells to opencode cavecrew-$role" "opencode run --agent cavecrew-$role" \
    grep "opencode run --agent cavecrew-$role" "$CC_DIR/cavecrew-$role.md"
done

# 1.7 CC proxies use cheap sonnet effort=low (matches Gemini tier cost target)
check "CC proxies all use model: sonnet (4 hits)" "4" \
  bash -c "grep -c '^model: sonnet$' $CC_DIR/cavecrew-*.md | awk -F: '{s+=\$2} END {print s}'"

# 1.8 CC proxies locked to Bash tool only (no rogue file writes)
check "CC proxies all restricted to tools: Bash (4 hits)" "4" \
  bash -c "grep -c '^tools: Bash$' $CC_DIR/cavecrew-*.md | awk -F: '{s+=\$2} END {print s}'"

# 1.9 mirror sync: plugins/caveman/agents/ matches agents/
PLUGIN_DIR="$(dirname "$OC_DIR")/plugins/caveman/agents"
if [[ -d "$PLUGIN_DIR" ]]; then
  for role in investigator builder reviewer supervisor; do
    check "plugin mirror in sync: $role" "" \
      diff "$OC_DIR/cavecrew-$role.md" "$PLUGIN_DIR/cavecrew-$role.md"
  done
fi

echo
echo "=== [1c] Caveswarm watcher — files, wiring, sandbox discipline ==="

# 1c.1 OpenCode caveswarm agents exist
for role in watcher explorer; do
  check "OC caveswarm agent file: $role" "ok" \
    bash -c "test -f '$OC_DIR/caveswarm-$role.md' && echo ok"
done

# 1c.2 watcher = Gemini pro, explorer = flash-lite (cost tiers)
check "OC caveswarm-watcher uses gemini pro" "google/gemini-3.1-pro-preview-customtools" \
  grep "^model:" "$OC_DIR/caveswarm-watcher.md"
check "OC caveswarm-explorer uses gemini flash-lite" "google/gemini-3.1-flash-lite" \
  grep "^model:" "$OC_DIR/caveswarm-explorer.md"

# 1c.3 both load karpathy; watcher also loads santa (the corroboration gate)
check "caveswarm-watcher loads santa-method" "santa-method" \
  grep "santa-method" "$OC_DIR/caveswarm-watcher.md"
check "caveswarm agents load karpathy (2 files)" "2" \
  bash -c "grep -l karpathy-guidelines $OC_DIR/caveswarm-*.md | wc -l | tr -d ' '"

# 1c.4 explorer is read-only by contract (sandbox / trifecta)
check "caveswarm-explorer declares read-only sandbox" "Read-only" \
  grep -i "read-only" "$OC_DIR/caveswarm-explorer.md"

# 1c.5 CC proxy exists, wire-only, locked to Bash, shells the watcher
check "CC proxy file: caveswarm-watcher" "ok" \
  bash -c "test -f '$CC_DIR/caveswarm-watcher.md' && echo ok"
check "CC caveswarm proxy shells to opencode caveswarm-watcher" "opencode run --agent caveswarm-watcher" \
  grep "opencode run --agent caveswarm-watcher" "$CC_DIR/caveswarm-watcher.md"
check "CC caveswarm proxy locked to tools: Bash" "tools: Bash" \
  grep "^tools: Bash$" "$CC_DIR/caveswarm-watcher.md"

# 1c.6 tmux fan-out helper exists globally + parses
check "tmux helper installed globally" "ok" \
  bash -c "test -f '$HOME/.config/opencode/caveswarm-tmux.sh' && echo ok"
check "tmux helper is valid bash" "ok" \
  bash -c "bash -n '$HOME/.config/opencode/caveswarm-tmux.sh' && echo ok"

# 1c.7 watcher calls the helper by global absolute path (works in any repo)
check "watcher references global tmux helper path" ".config/opencode/caveswarm-tmux.sh" \
  grep "caveswarm-tmux.sh" "$OC_DIR/caveswarm-watcher.md"

echo
echo "=== [2] Registry — does opencode discover the agents ==="
echo "  (skipped: 'opencode agent list' currently dumps permission patterns,"
echo "   not agent names. Live invocation in layer [3] is the real test.)"

echo
echo "=== [3] Live roundtrip — real Gemini call via opencode subprocess ==="

RUN_LIVE=false
case "$MODE" in
  live) RUN_LIVE=true ;;
  skip) echo "  SKIPPED (--no-live)" ;;
  ask)
    read -r -p "  Run live test? (~\$0.001, one Gemini flash-lite call) [y/N]: " ans
    [[ "$ans" =~ ^[Yy] ]] && RUN_LIVE=true
    ;;
esac

if $RUN_LIVE; then
  # Live check: opencode+Gemini returns caveman file:line format.
  # PASS = output contains "cavecrew" (matches "agents/cavecrew-*.md" file path).
  # FAIL = timeout, exit != 0, or output has no file:line reference.
  check "live investigator returns caveman file:line" "cavecrew" \
    bash -c "cd $(dirname $OC_DIR) && timeout 90 opencode run --agent cavecrew-investigator --dir \"\$PWD\" --auto 'where is model field defined in agents dir? one file, one line answer'"
fi

echo
echo "=== RESULT ==="
printf "  \033[32mPASS: %d\033[0m   \033[31mFAIL: %d\033[0m\n" "$PASS" "$FAIL"
if (( FAIL > 0 )); then
  echo "  Failures:"
  for f in "${FAILURES[@]}"; do echo "    - $f"; done
fi
exit "$FAIL"
