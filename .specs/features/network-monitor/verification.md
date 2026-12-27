# Network Monitor verification

**Verdict**: PASS after fixes (FAIL in round 1, at 2ae725d)
**Mutations**: 3 - probed C7, C23 (with C21), C6
**Proofs**: `proofs.md` at 918bd8c, 28 pass, 3 mutations killed
**Verifier**: independent sub-agent (author != verifier)

## Findings

| Finding | Evidence | Fix | Closed |
| --- | --- | --- | --- |
| After a restart and its enable both fail, `EnableFailed` stays set even when the adapter comes back another way (e.g. the user enables it) and the internet returns. The next outage only calls Enable instead of restarting (breaks MON-01 AC 3), and an adapter the user later disables is enabled by the monitor (breaks EDGE-01 case 1) | own example at HEAD, after fail, recovery, new outage: restarts expected 1, was 0; with the adapter disabled by the user: enables expected 0, was 1. `src/core.ps1:85-92`, `:131` | clear `EnableFailed` whenever the adapter is seen not disabled (also on recovery: the up path returns before the adapter is read); add a test for both cases | 918bd8c - C23, C21 |
| No test fails when `EnableFailed` is not cleared after a successful enable, so the monitor could override the user's disable unnoticed | mutation `src/core.ps1:89` not killed by `tests/run.sh 'failed restart'` | in `failed restart`, let the second enable work, then assert that a new outage restarts the adapter and that one disabled by the user stays disabled | 918bd8c - C23, mutation now killed |
| If the PC sleeps while a check is running, that check restarts the adapter right after wake, inside the 60 seconds (breaks MON-01 AC 6). Sleep is only measured before the probe, and C7's wake test only models sleep between checks | own example at HEAD, sleep of 3600 s inside a failing `Test-Internet`: restarts expected 0, was 1. `src/core.ps1:108-112`, `tests/monitor.Tests.ps1` `grace period` | measure sleep again after the probe, before `$inGrace` is computed; add a test with the sleep inside the probe | 918bd8c - C28 |
