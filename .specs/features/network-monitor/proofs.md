# network-monitor proofs

**HEAD**: 918bd8c
**Tree**: clean
**Result**: 28 pass, 0 fail; mutations 3 killed, 0 not

| Check | Proof | Ran | Passed | Result |
| --- | --- | --- | --- | --- |
| C1 | `tests/run.sh 'internet targets'` | 2 | - | pass |
| C2 | `tests/run.sh 'check interval'` | 2 | - | pass |
| C3 | `tests/run.sh 'one target is enough'` | 3 | - | pass |
| C4 | `tests/run.sh 'first failure'` | 2 | - | pass |
| C5 | `tests/run.sh 'ten minute wait'` | 1 | - | pass |
| C6 | `tests/run.sh 'new outage after recovery'` | 1 | - | pass |
| C7 | `tests/run.sh 'grace period'` | 2 | - | pass |
| C8 | `tests/run.sh 'only Ethernet'` | 1 | - | pass |
| C9 | `tests/run.sh 'outage start log'` | 2 | - | pass |
| C10 | `tests/run.sh 'router status'` | 3 | - | pass |
| C11 | `tests/run.sh 'restart log'` | 1 | - | pass |
| C12 | `tests/run.sh 'recovery log'` | 1 | - | pass |
| C13 | `tests/run.sh 'start log'` | 1 | - | pass |
| C14 | `tests/run.sh 'log rotation'` | 2 | - | pass |
| C15 | `tests/run.sh 'install registers and starts'` | 1 | - | pass |
| C16 | `tests/run.sh 'task runs at startup'` | 4 | - | pass |
| C17 | `tests/run.sh 'declined prompt'` | 1 | - | pass |
| C18 | `tests/run.sh 'reinstall'` | 1 | - | pass |
| C19 | `tests/run.sh 'uninstall'` | 1 | - | pass |
| C20 | `tests/run.sh 'program folder'` | 1 | - | pass |
| C21 | `tests/run.sh 'disabled by the user'` | 1 | - | pass |
| C22 | `tests/run.sh 'missing adapter'` | 1 | - | pass |
| C23 | `tests/run.sh 'failed restart'` | 6 | - | pass |
| C24 | `tests/run.sh 'restarts within a minute'` | 1 | - | pass |
| C25 | `tests/run.sh 'log write failure'` | 1 | - | pass |
| C27 | `tests/run.sh 'enabled again by the user'` | 1 | - | pass |
| C28 | `tests/run.sh 'sleep during a check'` | 1 | - | pass |
| C26 | `walk - results of the real install on Windows` | - | - | pass (Walked) |

## Mutations

| Mutation | Location | Killed |
| --- | --- | --- |
| C7 wake: sleep baseline never updated, grace renews forever | `src/core.ps1:113` | yes |
| C23/C21 flag that the monitor itself left the adapter off is never cleared | `src/core.ps1:89` | yes |
| C6 recovery does not clear the ten minute wait | `src/core.ps1:120` | yes |
