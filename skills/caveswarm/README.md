# caveswarm

A **watcher** that fans out several read-only explorer agents (each in its own detached tmux pane),
then refuses to trust their findings until **two independent reviewers both agree**. If they
disagree, it throws away the work and spawns fresh explorers — up to three rounds — before asking
you to decide.

It's built for one situation: **a question where a confident-but-wrong answer would cost you.**
Broad codebase archaeology, "does this refactor touch anything I don't expect," security-adjacent
audits. For anything routine, plain cavecrew is cheaper.

## How it works

1. **Watcher** writes a small spec (the goal + how you'll know it's done).
2. **Fan-out**: N explorers run in parallel tmux panes, each on a different angle, each read-only.
   They can't edit code and hold no secrets — so a malicious prompt has nothing to steal.
3. **Corroboration (the "santa" gate)**: two reviewers, each blind to the other, check the findings
   against the spec. Both must pass. If either finds a hole, the watcher spawns *new* explorers on
   just that hole and tries again.
4. **Exit**: only when both reviewers agree. Otherwise, after three rounds, it hands you the exact
   disagreement and asks how to proceed.

The key idea: **the respawn loop and the hallucination check are the same thing.** Two independent
reviewers disagreeing *is* the signal that something was hallucinated, and it's the only thing that
keeps the loop going.

## Requirements

- `opencode` and `tmux` on your PATH.
- Runs on Gemini (cheap). Your main Claude session only kicks it off.

## Invoke

```
/caveswarm "explore how config loading works and verify nothing reads a secret at import time"
```

See `SKILL.md` for the decision matrix and output contract.
