# Cardeal Ltda: infraestrutura de rede

Trabalho de Redes de Computadores (UFPel). Projeto de uma infraestrutura interna para a empresa fictícia Cardeal Ltda, domínio `cardeal.local`, montada em máquinas virtuais no VirtualBox (Debian 13, sem interface gráfica).

**Autores:** João Godinho e Matheus Persch.

## Máquinas e serviços

| VM | IP | Serviços | Pastas |
|---|---|---|---|
| gateway | 192.168.10.1 (LAN), NAT (WAN) | Gateway, NAT, DHCP | `gateway/`, `dhcp/` |
| infra | 192.168.10.10 | DNS (BIND), Web (Apache), Samba | `infra/`, `dns/`, `web/`, `samba/` |
| mail | 192.168.10.20 | Postfix e Dovecot | `email/` |
| cliente | DHCP (192.168.10.100 a 200) | máquina de testes | `cliente/` |

Rede interna: `192.168.10.0/24` (`cardeal-lan` no VirtualBox).

![Topologia](topologia/topologia.png)

## Estrutura

```
topologia/   diagrama da rede e script de criação das VMs
gateway/     IP da LAN, roteamento e NAT (firewall nftables)
dhcp/        servidor DHCP (roda na VM gateway)
infra/       IP fixo da VM infra
dns/ web/ samba/ email/   scripts e configs de cada serviço
cliente/     ferramentas de teste da VM cliente
wireshark/   capturas .pcapng (dhcp, dns, http, email)
relatorio/   prints das VMs e relatório final
DIARIO.md    anotações de cada passo (comandos, saídas, problemas)
PARECER.md   parecer prévio (plano) e como ficou a execução
ENTREGA.md   checklist: cada item do enunciado e onde está
```

Cada serviço tem scripts numerados na ordem de execução (`01-...`, `02-...`) e as configurações em `conf/`. Os scripts rodam como root dentro da VM.

## Entregáveis

1. Protocolos usados em cada serviço.
2. Capturas no Wireshark (DHCP, DNS, HTTP, e-mail) com análise.
3. Relatório (itens a a i do enunciado): [`relatorio/relatorio.pdf`](relatorio/relatorio.pdf).
4. Todos os scripts de configuração.

O mapa completo de cada item até o arquivo está em [ENTREGA.md](ENTREGA.md).
