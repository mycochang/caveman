# caveswarm — KNOWN ISSUES

Status as of 2026-07-13 (pm): **watcher orchestration loop PROVEN end-to-end live.**

## What works (live-verified)
- Full OODA loop: spec → `spawn` fan-out (3 explorers, detached tmux) → watcher-owned
  poll (`status`, exit 3 pending / 0 done) → `reap` (3× EXIT 0) → two isolated
  `cavecrew-reviewer` Task-spawns → `r1=pass r2=pass → corroboration=true` → synthesis.
  Run: `/var/tmp/caveswarm-live-r2`, goal "map .caveman-active flow", ~4 min wall.
- `caveswarm-explorer` / `caveswarm-watcher` opencode agents load + resolve.
- `scripts/caveswarm-tmux.sh` 3-mode contract (`spawn|status|reap`), mock + live green.
- CC proxy `~/.claude/agents/caveswarm-watcher.md` wire-only, Bash-locked.
- Static wiring: `tests/smoke-cavecrew.sh --no-live` → 37/37 PASS.

## Root causes of the old EXIT 124 hang (both fixed)
1. **Blocking helper.** Old script polled sentinels internally up to 20 min — longer than
   an opencode agent turn can hold a subprocess. Fix: helper is non-blocking; watcher owns
   the poll loop as short repeated `status` calls + `sleep 20` between.
2. **Stale agent copy.** opencode reads `~/.config/opencode/agents/caveswarm-watcher.md`,
   not the repo copy. The synced copy predated the 3-mode helper → watcher called the old
   1-arg form (`unknown mode`), then got permission-refused reading `~/.config/opencode/*`
   from a `--dir repo` session and died silently.

## Remaining gaps / sharp edges
- **Sync discipline:** repo `agents/caveswarm-*.md` + `scripts/caveswarm-tmux.sh` must be
  re-copied to `~/.config/opencode/{agents/,}` after every edit. No auto-sync yet — this is
  exactly the class of bug that burned run 1. Candidate: installer step or make target.
- Reviewer 2 model diversity: both reviewers currently `cavecrew-reviewer` (same Gemini
  model, isolated contexts). Santa prefers model-diverse r2 (external CLI) — not wired.
- Respawn round (disagreement path) never exercised live — both reviewers passed round 1.
  Needs a seeded-hallucination test to prove the gap-respawn branch.
- Not wired into installer (task #10). VTT fact-check + routing-table (#11) now unblocked.

## Do NOT
- Edit `~/.config/opencode/` copies directly — repo is source of truth, copy outward.
