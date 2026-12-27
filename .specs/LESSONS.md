# LESSONS - auto-maintained by scripts/lessons.py

> Machine-owned. Do NOT hand-edit. Changes are overwritten on the next `lessons.py` write.
> Canonical state lives in `.specs/lessons.json`. Edit lessons only via the script.
> promote_threshold=2 distinct features · window_days=45 · quarantine_threshold=2

## Confirmed (load these at Plan/Checks)

Corroborated across multiple features. Safe to apply as guidance.

_none_

## Candidates (under observation - do NOT load as guidance yet)

Seen once or not yet corroborated. Tracked, not trusted.

### L-001 - For every state flag, test the path that clears it, not only the path that sets it.
- signal: `surviving_mutant` · recurrence: 1 feature(s) · scope: `monitor` · harmful: 0
- features: network-monitor
- evidence: tests/run.sh 'failed restart' (monitor)
- last seen: 2026-12-27T11:04:28Z

### L-002 - Test a state change (sleep, disable) in the middle of an operation, not only between operations.
- signal: `ac_gap` · recurrence: 1 feature(s) · scope: `monitor` · harmful: 0
- features: network-monitor
- evidence: src/core.ps1 MON-01 AC 6 (monitor)
- last seen: 2026-12-27T11:04:34Z

## Quarantined (failed when applied - ignore)

A confirmed lesson that recurred alongside failure. Kept for the maintainer to review.

_none_
