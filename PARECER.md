# Parecer sobre o trabalho de Infraestrutura de Redes: viabilidade e plano

**Disciplina:** Redes de Computadores, UFPel
**Alunos:** João Godinho e Matheus Persch

> Transcrição em Markdown do parecer prévio entregue em PDF (`parecer-joao-godinho-matheus-persch.pdf`), pra ficar versionado e legível no git. O texto original vem primeiro, sem alterações de conteúdo. O [adendo](#adendo-como-ficou-a-execução) no final compara o plano com o que foi feito.

## O que o cliente quer

A Cardeal Ltda precisa de uma rede interna (LAN) onde os funcionários trocam e-mail, acessam a página Web da empresa, compartilham arquivos e ainda conseguem sair para a internet.

## O que deve ser feito

Montar essa rede em pelo menos 3 VMs Linux no VirtualBox, configurando DNS, Web, compartilhamento de arquivos (SMB), e-mail, DHCP e o Gateway. Domínio `cardeal.local`, rede `192.168.10.0/24`.

## Plano de execução

1. **Subir as VMs no VirtualBox.** Três VMs Linux de servidor mais uma de cliente. Criar a rede interna do VirtualBox para a LAN e deixar a VM de gateway com duas placas, uma na rede interna e outra em NAT para a internet.
2. **Configurar o Gateway.** Ativar o roteamento e o NAT (iptables) na VM de gateway, para a LAN alcançar a internet.
3. **Configurar o DHCP** (isc-dhcp-server) na VM de gateway. Entregar aos clientes a faixa `192.168.10.100-200`, máscara `255.255.255.0`, gateway `192.168.10.1` e o DNS. Os servidores ficam com IP fixo fora dessa faixa.
4. **Configurar o DNS** (BIND9) na VM de gateway. Criar a zona `cardeal.local` com os registros `www.cardeal.local` e `mail.cardeal.local`, mais o MX apontando para o servidor de e-mail.
5. **Configurar o servidor Web** (Apache) na VM de conteúdo, com IP fixo, servindo a página em `www.cardeal.local`.
6. **Configurar o SMB** (Samba) na mesma VM, criando a pasta compartilhada da rede.
7. **Configurar o e-mail** na VM de correio. Postfix para envio (SMTP) e Dovecot para leitura (IMAP/POP3), criando as contas `usuario@cardeal.local`.
8. **Testar tudo pelo cliente.** Pegar IP via DHCP, resolver os nomes, abrir a página, acessar os arquivos e trocar e-mail entre dois usuários.
9. **Capturar com o Wireshark** o DHCP, DNS, HTTP e e-mail, e analisar os pacotes.
10. **Montar o relatório e versionar no git** com a topologia, as configs e os scripts.

## Parecer

O projeto é viável. Roda tudo em software livre sobre Linux dentro do VirtualBox, sem custo de licença nem hardware especial, em um notebook comum. Os protocolos (DHCP, DNS, HTTP, SMB, SMTP, IMAP) são todos padrão e bem documentados. A ordem do plano respeita as dependências entre os serviços, começando por rede, DHCP e DNS, que é a base, e deixando o e-mail por último por ser o mais trabalhoso. Dá pra entregar dentro do prazo.

---

## Adendo: como ficou a execução

Escrito depois da entrega, conferindo o plano contra o repositório e o [DIARIO.md](DIARIO.md). Dos 10 passos, 8 foram feitos como planejado e 2 tiveram desvio justificado.

| # | Passo do plano | Situação | Onde está |
|---|---|---|---|
| 1 | VMs no VirtualBox | Feito: gateway, infra, mail e cliente, rede interna `cardeal-lan`, gateway com NAT + LAN | `topologia/criar-vms.sh`, `topologia/topologia.png`, DIARIO Etapas 3 a 7 e 12 |
| 2 | Roteamento e NAT | **Desvio 1:** `nftables` no lugar do `iptables` | `gateway/`, DIARIO Etapa 5 |
| 3 | DHCP na gateway | Feito: faixa `.100` a `.200`, máscara, gateway `.1`, DNS `192.168.10.10` (e `1.1.1.1` de contingência) | `dhcp/`, DIARIO Etapa 5 |
| 4 | DNS (BIND9) | **Desvio 2:** na VM infra (`192.168.10.10`) e não na gateway. Zona com `www`, `mail`, MX e zona reversa | `dns/`, DIARIO Etapa 9 |
| 5 | Web (Apache) com IP fixo | Feito na infra, `www.cardeal.local` | `web/`, DIARIO Etapa 10 |
| 6 | SMB (Samba) na mesma VM | Feito: pasta `empresa`, usuários `joao` e `matheus` com senha | `samba/`, DIARIO Etapa 11 |
| 7 | E-mail (Postfix + Dovecot) | Feito na VM mail (`192.168.10.20`): SMTP, IMAP e POP3, contas `joao@` e `matheus@cardeal.local` | `email/`, DIARIO Etapas 13 e 14 |
| 8 | Testes pela cliente | Feito: DHCP, nomes, página, arquivos e e-mail entre os dois usuários | `cliente/`, DIARIO Etapas 6 a 14 |
| 9 | Capturas no Wireshark | Feito: DHCP, DNS, HTTP e SMTP, com análise | `wireshark/`, DIARIO Etapas 15 e 16 |
| 10 | Relatório e git | Feito | `relatorio/relatorio.pdf`, este repositório |

### Por que os desvios

- **nftables no lugar do iptables:** o `nftables` é o substituto moderno do `iptables` e o padrão do Debian 13, que nem traz o `iptables` instalado. O resultado é o mesmo (encaminhamento da LAN pra WAN e mascaramento), com as regras num arquivo único e legível (`gateway/conf/nftables.conf`).
- **DNS na infra:** a gateway faz só o trabalho de borda (rotear, NAT e DHCP), então um erro no BIND não derruba a rede. O DNS fica junto do Web, que é pra onde o `www` aponta, e a infra tinha memória de sobra. Não muda protocolo nem funcionalidade: o DHCP entrega `192.168.10.10` como DNS. Contrapartida: se a infra cair, perde DNS, Web e Samba juntos (aceitável num laboratório; por isso o `1.1.1.1` ficou como DNS de contingência).

### Além do plano

- Checklist de entrega em [ENTREGA.md](ENTREGA.md), ligando cada item do enunciado ao arquivo correspondente.
- Ajustes de segurança no Postfix (`VRFY` desligado) e no Apache (sem listagem de pastas), registrados no DIARIO, Etapa 17.
