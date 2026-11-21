# Cardeal Ltda: infraestrutura de rede

Trabalho de Redes de Computadores (UFPel). Projeto de uma infraestrutura interna para a empresa fictícia Cardeal Ltda, domínio `cardeal.local`, montada em máquinas virtuais no VirtualBox.

## Serviços

| Serviço | Software | Pasta |
|---|---|---|
| Gateway (WAN/LAN, NAT) | a definir | `gateway/` |
| DHCP | a definir | `dhcp/` |
| DNS | BIND | `dns/` |
| Web | Apache | `web/` |
| Arquivos (SMB) | Samba | `samba/` |
| E-mail | Postfix + Dovecot | `email/` |

## Estrutura

```
topologia/   diagrama da rede
dns/ dhcp/ web/ samba/ email/ gateway/   scripts e configs de cada serviço
wireshark/   capturas .pcapng (dhcp, dns, http, email)
relatorio/   relatório final
DIARIO.md    anotações de cada passo (comandos, saídas, problemas)
```

## Entregáveis

1. Protocolos usados em cada serviço.
2. Capturas no Wireshark (DHCP, DNS, HTTP, e-mail) com análise.
3. Relatório (itens a a i do enunciado).
4. Todos os scripts de configuração.
