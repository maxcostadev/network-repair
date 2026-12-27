# Network Monitor Context

**Gathered:** 2026-12-26
**Status:** Investigation done, driver updated, spec written and waiting for approval

## Implementation Decisions

- Port exhaustion events (Tcpip 4231/4266) match the outages - user: "sim as quedras coincidem com os horarios"
- Restart trigger - user: "sempre que a internet cair"
- Rhythm - user: "basta identificar que a internet caiu 1x e reiniciar 1x que vai voltar"
- Visibility - user: "invisivel"
- Investigate who exhausts the ports before continuing - user: "investigar mais um pouco pra saber o porque que isso acontece e quem é o culpado"

## Root-Cause Findings (2026-12-26, read-only investigation)

- Tcpip 4231/4266 are false alarms, not the outage cause. Reproduced here: 12/150000 UDP and 10/150000 TCP binds failed with 10055 while ~220 TCP / 58 UDP ports were in use; every immediate retry worked, port 65535 was never handed out, internet stayed up. Matches microsoft/WSL#42170.
- Real outage signature: NCSI/Operational event 4042, `SuspectArpProbeFailed` on "Ethernet" (GUID 2C053CDA-06B6-4217-AA48-E880F18ADCA9): the gateway stops answering ARP while Windows logs no link-down first. 98 times since 2026-06-12, 27 of them since 2026-11-16.
- Of those 27, 18 were followed by a network disconnect/reconnect within 5 minutes; when it is an adapter restart, internet returns about 10-15 s later.
- Only 4 of 98 ARP failures are within 10 minutes of a port event. Failures also happen with WSL off.
- Not settled: adapter/driver vs cable vs router port. An adapter restart renegotiates the link, so it can clear any of them.
- Driver in use: Microsoft inbox rtcx21x64.sys 1.0.0.14 (2017). Reports conflict on whether the Realtek driver is better; treat a swap as an experiment.

## Open

- (closed 2026-12-26) When the restart does not bring the internet back, wait 10 minutes and try again - user: "ok pode fazer"
- Does the rest of the house keep internet through the router during an outage?

## Driver Change

- 2026-12-26 22:48 - user: "atualize o drive pra mim". Ethernet moved from Microsoft inbox 1.0.0.14 to Realtek 1168.30.508.2026 (Microsoft Update Catalog, published as oem65.inf). No other change made at the same time.
- Baseline to compare against: 27 `SuspectArpProbeFailed` events from 2026-11-16 to 2026-12-26.
- Rollback (admin): `pnputil /delete-driver oem65.inf /uninstall /force`, then `pnputil /scan-devices`
