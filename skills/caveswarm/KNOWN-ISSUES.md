# caveswarm — KNOWN ISSUES (WIP, loop unproven)

Status as of 2026-07-13: **the watcher orchestration loop does NOT work end-to-end yet.**

## What works
- `caveswarm-explorer` / `caveswarm-watcher` opencode agents load + resolve (exit 0).
- `scripts/caveswarm-tmux.sh` proven via mock run: spawns detached panes, writes `.done`
  sentinels, polls, reports, correct exit code.
- CC proxy `~/.claude/agents/caveswarm-watcher.md` wire-only, Bash-locked.
- Static wiring: `tests/smoke-cavecrew.sh --no-live` → 37/37 PASS.

## What is BROKEN / unproven
- **The watcher never fans out.** Two live runs:
  1. Trivial goal → watcher answered solo (hit its own "overkill, skip" rule). Loop untested.
  2. Genuine 3-angle goal → **EXIT 124 (timeout, 8 min), zero output, no tmux session, no scratch.**
     The Gemini-pro watcher could not (or did not) execute `bash ~/.config/opencode/caveswarm-tmux.sh`
     + `Task`-spawn reviewers within opencode's agent runtime. It hung.

## Suspected cause (untested hypotheses)
- opencode agent runtime may not let a `mode: primary` agent shell out to a long-blocking bash
  script the way the prompt assumes (the helper blocks up to 20 min polling sentinels — the agent
  likely can't hold that).
- `Task`-spawn of `cavecrew-reviewer` from inside a watcher agent may not be wired / permitted.
- The watcher prompt describes the loop but opencode may need explicit tool-permission grants
  (`bash`, `task`) in frontmatter — currently omitted (inherits defaults).

## Debug recipe (do this OFF the expensive Opus session — run in your terminal)
```
# watch Gemini's actual tool calls live — see WHERE it hangs:
opencode run --agent caveswarm-watcher --dir ~/repos/caveman \
  'goal that needs 3 angles...'   # no --auto, no background; watch the TUI

# likely fixes to try, cheapest first:
# 1. make the helper non-blocking: spawn panes, return immediately, watcher polls sentinels itself
# 2. add explicit tools/permission block to caveswarm-watcher.md frontmatter (bash:true, task:...)
# 3. shorten the helper poll cap (40*30s=20min is longer than any agent turn budget)
# 4. test Task-spawn in isolation: a minimal watcher that only spawns ONE reviewer
```

## Do NOT
- Ship this in the installer as "working" (task #10 stays blocked).
- Build the VTT fact-check or routing-table (#11) on top — both depend on this loop firing.
