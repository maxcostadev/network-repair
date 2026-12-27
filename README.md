# Network Repair

Reinicia a placa de rede "Ethernet" do Windows quando a internet cai e registra cada queda.

## Instalar

1. Dê dois cliques em `install.cmd`.
2. Clique em "Sim" quando o Windows pedir permissão de administrador.

O monitor começa na hora e inicia com o Windows, sem janela. Para atualizar, rode `install.cmd` de novo.

## Remover

Dê dois cliques em `uninstall.cmd`. O log é mantido.

## Como funciona

- A cada 10 segundos, tenta conectar em 1.1.1.1 e 8.8.8.8. A internet só é considerada caída se os dois falharem.
- Na primeira falha, reinicia a placa. Se a internet não voltar, espera 10 minutos antes de reiniciar de novo.
- Não reinicia a placa nos primeiros 60 segundos depois de ligar ou acordar o PC.
- Não mexe na placa se você a desabilitou.

## Log

`C:\ProgramData\NetworkRepair\monitor.log`. Ao chegar a 1 MB, vira `monitor.old.log`.

```
2026-12-27 10:00:05 Internet caiu. Roteador: não respondeu.
2026-12-27 10:00:09 Placa reiniciada: ok.
2026-12-27 10:00:18 Internet voltou. Duração da queda: 13 segundos.
```

- **Roteador não respondeu:** o problema está entre o PC e o roteador: placa, driver, cabo ou porta.
- **Roteador respondeu:** o problema está depois do roteador, em geral no provedor.
- **"O PC acabou de ligar ou acordar":** a rede ainda estava subindo. Não conte como queda.

## Testes

No WSL: `tests/run.sh`. Usa o Pester 3.4, que já vem no Windows.
