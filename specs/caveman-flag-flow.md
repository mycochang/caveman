# Spec: caveman-flag-flow

**Owner:** cavecrew-supervisor
**Status:** done
**Created:** 2026-07-13

## Goal

Map how the caveman flag file (.caveman-active) flows through this repo — who writes it, who reads it, and what modes it carries.

## Done-when (falsifiable)

- [x] Identified all scripts/components that write or update `.caveman-active`
- [x] Identified all scripts/components that read `.caveman-active`
- [x] Listed all mode values it can hold, including default values

## Invariants (must not break)

- Read-only investigation, no code mutation allowed
- Exact file paths and line numbers provided in findings

## Out-of-scope

- Changing how the flag works
- Fixing bugs related to the flag

## Budget

- Investigators: 3 max
- Builders: 2 max
- Escalations before user: 1

## Assumptions (state now, kill later)

- `.caveman-active` is actually used in this codebase
- Modes are hardcoded or defined in a localized configuration

## Dispatch log

| Turn | Agent | Goal | Verdict |
|------|-------|------|---------|
| 1    | cs-caveman-flag-flow | Map flag writers, readers, modes | done 3/3 |
| 1    | cavecrew-reviewer (1) | Review findings | pass |
| 1    | cavecrew-reviewer (2) | Review findings | pass |

## Escalation trail
