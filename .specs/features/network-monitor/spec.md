# Network Monitor Specification

**Approved**: 2026-12-27 - user: "aprovado pode construir"

## Problem Statement

A placa "Ethernet" (Realtek PCIe GbE) para de falar com o roteador enquanto o Windows continua mostrando o cabo conectado. Aconteceu 27 vezes entre 16/11 e 26/12/2026, e a internet só volta quando o usuário desabilita e habilita a placa. O driver foi trocado em 26/12/2026; o monitor religa a placa sozinho se a falha voltar e registra cada queda, o que mostra se a troca resolveu.

## Goals

- [ ] A internet volta sem ação do usuário quando reiniciar a placa resolve a queda
- [ ] Cada queda fica registrada com início, fim e estado do roteador

## Out of Scope

| Feature | Reason |
| ------- | ------ |
| Ícone, janela ou notificação | O usuário escolheu "invisivel" |
| Corrigir o alarme falso de portas (Tcpip 4231/4266) | Não causa as quedas |
| Atualizar ou trocar drivers | Já feito à parte em 26/12/2026 |
| Reiniciar o roteador, o Wi-Fi ou outras placas | O problema é só na placa "Ethernet" |

---

## Assumptions & Open Questions

| Assumption / decision | Chosen default | Rationale | Confirmed? |
| --------------------- | -------------- | --------- | ---------- |
| Quando reiniciar | Sempre que a internet cair, mesmo se o roteador responder | "sempre que a internet cair" | y |
| Falhas antes de agir | 1 verificação | "basta identificar que a internet caiu 1x e reiniciar 1x" | y |
| Reinício que não resolve | Esperar 10 minutos e tentar de novo | "ok pode fazer" | y |
| Visibilidade | Sem janela, só log | "invisivel" | y |
| O que é "internet caiu" | 1.1.1.1:443 e 8.8.8.8:443 sem conexão TCP em 3 s, na mesma verificação | Dois destinos evitam reiniciar porque um só site falhou | n |
| Intervalo entre verificações | 10 s | Detecta a queda em até cerca de 13 s com tráfego mínimo | n |
| Ligar ou acordar o PC | 60 s sem reiniciar a placa | A rede leva até cerca de 25 s para subir; sem isso haveria reinício à toa | n |
| Placa desabilitada pelo usuário | Não mexer | Desabilitar de propósito não é queda | n |
| Tecnologia | PowerShell 5.1 em tarefa agendada, conta SYSTEM | Já vem no Windows 11; reiniciar a placa exige administrador | n |
| Log | `C:\ProgramData\NetworkRepair\monitor.log`, 1 MB mais um arquivo anterior | Guarda meses de quedas sem crescer sem limite | n |

**Open questions:** none - all resolved or logged above.

---

## User Stories

### P1: Religar a placa sozinho ⭐ MVP

**User Story**: Como dono do PC, quero que a placa seja reiniciada quando a internet cair, para a conexão voltar sem eu fazer nada.

**Why P1**: É o pedido original.

**Acceptance Criteria**:

1. WHILE the monitor is running the system SHALL check the internet every 10 seconds by opening TCP connections to 1.1.1.1:443 and 8.8.8.8:443 with a 3-second timeout each
2. WHEN at least one of the two connections succeeds THEN the system SHALL treat the internet as up
3. WHEN both connections fail in one check THEN the system SHALL restart the "Ethernet" adapter once
4. WHILE the internet has not returned since the last restart the system SHALL wait 10 minutes from that restart before restarting the adapter again
5. WHEN the internet has returned after a restart and a later check fails THEN the system SHALL restart the adapter without the 10-minute wait
6. WHILE fewer than 60 seconds have passed since the monitor started or the PC woke from sleep the system SHALL leave the adapter untouched
7. The system SHALL restart only the adapter named "Ethernet"

**Independent Test**: Com verificação e reinício simulados, uma falha gera um reinício; falha contínua gera o segundo só após 10 minutos.

---

### P2: Registrar as quedas

**User Story**: Como dono do PC, quero um histórico das quedas, para saber se o driver novo resolveu e onde está o defeito.

**Why P2**: O monitor já religa a placa sem isso, mas a causa continuaria desconhecida.

**Acceptance Criteria**:

1. WHEN an outage starts THEN the system SHALL log its date and time and whether the router answered a ping
2. WHEN the adapter is restarted THEN the system SHALL log the date, time and result of the restart
3. WHEN the internet returns THEN the system SHALL log the date, time and duration of the outage in seconds
4. WHEN the monitor starts THEN the system SHALL log the driver version of the "Ethernet" adapter
5. WHEN `monitor.log` reaches 1 MB THEN the system SHALL rename it to `monitor.old.log`, replacing the previous one, and start a new `monitor.log`

**Independent Test**: Simular uma queda e ler no log início, reinício e retorno com a duração.

---

### P1: Instalar e remover ⭐ MVP

**User Story**: Como dono do PC, quero instalar com dois cliques e poder remover, para o monitor rodar sempre sem eu lembrar dele.

**Why P1**: Sem iniciar com o Windows, o monitor não estaria ativo na hora da queda.

**Acceptance Criteria**:

1. WHEN the user runs `install.cmd` and accepts the administrator prompt THEN the system SHALL register the scheduled task "NetworkRepair" and start it
2. WHEN Windows starts THEN the system SHALL run the monitor before any user signs in and without showing a window
3. IF the user declines the administrator prompt THEN the system SHALL show a message saying that nothing was installed
4. WHEN `install.cmd` runs with the monitor already installed THEN the system SHALL replace it and leave exactly one monitor running
5. WHEN the user runs `uninstall.cmd` and accepts the administrator prompt THEN the system SHALL stop the monitor and remove the task and its program files, keeping the log
6. The system SHALL keep its program files in a folder that only administrators can change

**Independent Test**: Instalar, ver a tarefa em execução, desinstalar e ver que ela sumiu.

---

## Edge Cases

- IF the "Ethernet" adapter was disabled before the outage was detected THEN the system SHALL leave it disabled
- IF the "Ethernet" adapter is not found THEN the system SHALL log it once and keep checking
- IF the restart command fails THEN the system SHALL enable the adapter and log the error
- IF the monitor process stops unexpectedly THEN the system SHALL start it again within 1 minute
- IF the log cannot be written THEN the system SHALL keep checking and restarting the adapter
- WHILE fewer than 60 seconds have passed since the monitor last saw the "Ethernet" adapter disabled the system SHALL leave the adapter untouched (EDGE-02, added after the real test on 2026-12-27)

---

## Requirement Traceability

| Requirement ID | Story | Phase | Status |
| -------------- | ----- | ----- | ------ |
| MON-01 | P1: Religar a placa sozinho | - | Implemented |
| LOG-01 | P2: Registrar as quedas | - | Implemented |
| INST-01 | P1: Instalar e remover | - | Implemented |
| EDGE-01 | Edge Cases | - | Implemented |
| EDGE-02 | Edge Cases | - | Implemented |

**Coverage:** 5 total, 5 mapped to checks

---

## Sources

- `context.md` - respostas do usuário e investigação de 26/12/2026

---

## Success Criteria

- [ ] Em uma queda que o reinício resolve, a internet volta em até 60 segundos sem ação do usuário
- [ ] Em uma queda do provedor, a placa reinicia no máximo uma vez a cada 10 minutos
- [ ] Após duas semanas, o log mostra quantas quedas houve com o driver novo

---

## Checks

**Mutations**: 3
**Build**: none - PowerShell scripts, nothing to compile

**C1** - The probe opens 1.1.1.1:443 and 8.8.8.8:443 with a 3-second timeout (MON-01, AC 1)
Proof: `tests/run.sh 'internet targets'`

**C2** - Checks start 10 seconds apart, probe time included (MON-01, AC 1)
Proof: `tests/run.sh 'check interval'`

**C3** - One target answering means the internet is up (MON-01, AC 2)
Proof: `tests/run.sh 'one target is enough'`

**C4** - One failed check restarts the adapter exactly once (MON-01, AC 3)
Proof: `tests/run.sh 'first failure'`

**C5** - With the internet still down, the second restart comes 600 seconds after the first, not before (MON-01, AC 4)
Proof: `tests/run.sh 'ten minute wait'`

**C6** - A new outage after recovery restarts at once (MON-01, AC 5)
Proof: `tests/run.sh 'new outage after recovery'`

**C7** - No restart in the first 60 seconds after start or wake (MON-01, AC 6)
Proof: `tests/run.sh 'grace period'`

**C8** - Only the adapter named Ethernet is restarted (MON-01, AC 7)
Proof: `tests/run.sh 'only Ethernet'`

**C9** - The outage line has date, time and router status (LOG-01, AC 1)
Proof: `tests/run.sh 'outage start log'`

**C10** - The router status is respondeu, não respondeu or sem rota (LOG-01, AC 1)
Proof: `tests/run.sh 'router status'`

**C11** - The restart line has date, time and result (LOG-01, AC 2)
Proof: `tests/run.sh 'restart log'`

**C12** - The recovery line has the outage duration in seconds (LOG-01, AC 3)
Proof: `tests/run.sh 'recovery log'`

**C13** - The start line has the driver version (LOG-01, AC 4)
Proof: `tests/run.sh 'start log'`

**C14** - At 1 MB the log becomes monitor.old.log and a new one starts (LOG-01, AC 5)
Proof: `tests/run.sh 'log rotation'`

**C15** - Install registers the NetworkRepair task and starts it (INST-01, AC 1)
Proof: `tests/run.sh 'install registers and starts'`

**C16** - The task runs at startup as SYSTEM with a hidden window (INST-01, AC 2)
Proof: `tests/run.sh 'task runs at startup'`

**C17** - Declining the administrator prompt says nothing was installed (INST-01, AC 3)
Proof: `tests/run.sh 'declined prompt'`

**C18** - Reinstalling stops the old monitor and registers one task (INST-01, AC 4)
Proof: `tests/run.sh 'reinstall'`

**C19** - Uninstall removes task and program and keeps the log (INST-01, AC 5)
Proof: `tests/run.sh 'uninstall'`

**C20** - Program files live under Program Files (INST-01, AC 6)
Proof: `tests/run.sh 'program folder'`

**C21** - An adapter disabled by the user stays disabled (EDGE-01, case 1)
Proof: `tests/run.sh 'disabled by the user'`

**C22** - A missing adapter is logged once and checks go on (EDGE-01, case 2)
Proof: `tests/run.sh 'missing adapter'`

**C23** - A failed restart enables the adapter and logs the error (EDGE-01, case 3)
Proof: `tests/run.sh 'failed restart'`

**C24** - The task starts a stopped monitor within 1 minute (EDGE-01, case 4)
Proof: `tests/run.sh 'restarts within a minute'`

**C25** - A log that cannot be written stops nothing (EDGE-01, case 5)
Proof: `tests/run.sh 'log write failure'`

**C27** - An adapter the user just enabled again gets 60 seconds to connect (EDGE-02)
Proof: `tests/run.sh 'enabled again by the user'`

**C28** - A sleep in the middle of a check also gives 60 seconds without restart (MON-01, AC 6)
Proof: `tests/run.sh 'sleep during a check'`

**C26** - Installed on the real PC: task running, killed monitor back within 1 minute, uninstall clean (INST-01, AC 1-6; EDGE-01, case 4)
Proof: walk - results of the real install on Windows

---

## Handoff

**Settled mid-build:** none
**Dispatched:** Verifier at 2ae725d - returned
**Walked:** Real PC, Windows 11, 2026-12-27.
- Instalar e remover: `install.cmd` registered the task (SYSTEM, session 0, Running). Killed process came back in 25 s. Reinstall left 1 process and 1 task. Uninstall removed task, process and program folder and kept the log. Program folder is read-only for Users.
- Religar a placa e registrar: with a wrong physical address set for the router, the log showed "Internet caiu. Roteador: não respondeu." and "Placa reiniciada: ok." at 07:53:34 and "Internet voltou. Duração da queda: 17 segundos." at 07:53:50.
- Placa desabilitada pelo usuário: stayed disabled for 25 s and was not restarted after being enabled.
- Not walked: Windows boot, real sleep and wake, declining the administrator prompt.
