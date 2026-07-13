---
name: caveswarm
description: >
  Decision guide for the caveswarm watcher — a fan-out-then-corroborate
  orchestration on top of cavecrew. Use when a goal needs multiple
  investigation angles AND protection against a single agent hallucinating.
  Triggers: "explore broadly and verify", "fan out and cross-check",
  "corroborate before trusting", "/caveswarm".
---

Caveswarm = one watcher that fans out N read-only explorers into detached tmux panes, then gates
their findings through a santa corroboration loop. It sits above cavecrew: cavecrew delegates one
role at a time; caveswarm orchestrates a whole verify-until-corroborated loop.

## When to use caveswarm vs alternatives

| Task | Use |
|---|---|
| Broad question, multiple angles, must not trust a single agent | `caveswarm-watcher` |
| Bounded multi-turn task, one spec, single-reviewer fine | `cavecrew-supervisor` |
| "Where is X / what calls Y" | `cavecrew-investigator` |
| Surgical ≤2-file edit | `cavecrew-builder` |
| One-line answer you already know | Main thread |

Rule of thumb: **reach for caveswarm only when a wrong-but-plausible answer is expensive.** The
santa dual-review costs 2× reviewers per round — pay it when hallucination risk is real, not for
routine locates.

## The loop (santa is the invariant)

```
watcher → cave-spec → fan out N explorers (tmux panes, read-only, self-review)
        → collect findings
        → 2 INDEPENDENT reviewers (no shared context, identical rubric)
        → corroboration = both PASS
            ├─ true  → synthesize, STOP
            └─ false → respawn FRESH explorers on the gap  (this IS the santa fix-round)
        → cap 3 rounds → escalate:user
```

The respawn is not a separate decision — `corroboration != true` (reviewers disagree) is the sole
thing that keeps the loop running, and dual-PASS is the sole exit.

## Sandbox (lethal-trifecta)

Explorers are read-only (`Read`/`Grep`/`Glob` only; no write/bash-mutate/webfetch) and run with no
host creds beyond the model API key. Untrusted goal text + no private data + no external comms =
trifecta broken; prompt injection can't exfiltrate. (Phase 2: full Docker devcontainer with an
egress firewall for stronger isolation.)

## Output contract

Watcher returns caveman-format:
```
observe: <angles>
fanout:  <session>, <n> explorers, sentinels n/n
review:  r1=<pass|fail> r2=<pass|fail> → corroboration=<bool>
decide:  <synthesize|respawn gap:...|escalate>
round:   r/3
```
Terminal: `done. corroborated. spec: <slug>.md` + synthesis, OR
`escalate: user. disagreement: <line>. options: a|b|c.`

## What NOT to do

- Don't use caveswarm for a known one-liner — the fan-out + dual-review is pure overhead.
- Don't pass one reviewer's verdict to the other — that breaks santa independence, defeats the gate.
- Don't skip the cave-spec — the reviewers judge findings against it; no spec = nothing to corroborate.
- Don't let explorers write source — they're read-only by contract; edits route to `cavecrew-builder`.

## Substrate

Runs on opencode + Gemini via tmux. Requires `opencode` and `tmux` on PATH. Pi/caveman-code are a
future substrate swap (not wired).

## Auto-clarity (inherited)

Explorers and watcher drop caveman → normal English for security warnings, irreversible-action
confirmations, and any output where fragment ambiguity risks misread. Resume after.
