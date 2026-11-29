# Checklist de entrega

Cada item do enunciado ("Projeto de uma Infraestrutura de uma Empresa") e onde ele está neste repositório. Os detalhes de cada passo (comandos, saídas e problemas) estão no [DIARIO.md](DIARIO.md), e o texto final no [relatório](relatorio/relatorio.pdf).

## Serviços pedidos

| Pedido do enunciado | Como foi atendido | Arquivos |
|---|---|---|
| DNS do domínio `cardeal.local`, resolvendo `www` e `mail` | BIND na infra (`192.168.10.10`), zonas direta e reversa, MX | `dns/` |
| Web com endereço estático, acessível por `www.cardeal.local` | Apache na infra, `VirtualHost` próprio | `web/` |
| Arquivos compartilhados por SMB | Samba na infra, pasta `empresa` com usuário e senha | `samba/` |
| E-mail com endereço estático e contas `usuario@cardeal.local` | Postfix + Dovecot na mail (`192.168.10.20`), contas `joao@` e `matheus@cardeal.local` | `email/` |
| DHCP com faixa fora dos servidores, máscara, gateway e DNS | `isc-dhcp-server` na gateway: `.100` a `.200`, `255.255.255.0`, `192.168.10.1`, DNS `192.168.10.10` | `dhcp/` |
| Gateway com WAN e LAN, acesso da rede interna à externa | Roteamento + NAT com `nftables` na gateway | `gateway/` |

## Elaboração e entrega

### 1. Protocolos de cada serviço

| Serviço | Aplicação | Transporte | Rede |
|---|---|---|---|
| Endereçamento automático | DHCP | UDP 67/68 | IP (broadcast no início) |
| Nomes | DNS | UDP 53 | IP |
| Página da empresa | HTTP | TCP 80 | IP |
| Arquivos | SMB 2/3 | TCP 445 | IP |
| Envio de e-mail | SMTP | TCP 25 | IP |
| Leitura de e-mail | IMAP / POP3 | TCP 143 / 110 | IP |
| Saída pra internet | (qualquer) | (qualquer) | IP com NAT na gateway; ICMP nos testes de ping |

Abaixo de tudo, Ethernet na rede interna `cardeal-lan`. Explicação completa no relatório (itens 1 e 3e).

### 2. Capturas no Wireshark (`wireshark/`)

| Item | Arquivo | Resposta |
|---|---|---|
| 2a. DHCP: troca de mensagens, IP de origem e destino | `dhcp.pcapng` | Discover e Request: `0.0.0.0` → `255.255.255.255` (broadcast). Offer e Ack: `192.168.10.1` (gateway) → `192.168.10.101` (cliente). Release: `192.168.10.101` → `192.168.10.1`. |
| 2b. DNS: nome da consulta e servidor que respondeu | `dns.pcapng` | Consulta `www.cardeal.local` (tipo A). Respondeu `192.168.10.10`, o BIND da infra, com resposta autoritativa (`aa`) `A 192.168.10.10`. |
| 2c. HTTP: handshake TCP, GET e URL | `http.pcapng` | SYN, SYN-ACK, ACK entre `192.168.10.101` e `192.168.10.10:80`, depois `GET / HTTP/1.1` com `Host: www.cardeal.local`. URL: `http://www.cardeal.local/`. |
| 2d. E-mail: qual parte iniciou a comunicação | `email.pcapng` | A cliente (`192.168.10.101`), com o SYN pra `192.168.10.20:25`. O servidor só manda o banner `220` depois da conexão aberta. |

Prints: `relatorio/wireshark-*.png`. Análise completa: DIARIO Etapas 15 e 16.

### 3. Relatório (`relatorio/relatorio.pdf`)

| Item | Onde mais aparece no repositório |
|---|---|
| a. Infraestrutura e topologia | `topologia/topologia.png` (fonte `topologia.svg`), `README.md` |
| b. Configuração das VMs | `topologia/criar-vms.sh`, prints `relatorio/*-sistema-*.png`, `*-armazenamento.png`, `*-rede-*.png` |
| c. Endereçamento (servidores e faixa dinâmica) | DIARIO "Decisões de projeto", `dhcp/conf/dhcpd.conf`, `dns/conf/db.cardeal.local` |
| d. Testes | DIARIO Etapas 6 a 14, prints `relatorio/cliente-testes-*.png` |
| e. Protocolos da aplicação até a rede | tabela do item 1 acima |
| f. Capturas | `wireshark/*.pcapng`, `relatorio/wireshark-*.png` |
| g. Análise das capturas | DIARIO Etapas 15 e 16, tabela do item 2 acima |
| h. Justificativas | DIARIO "Decisões de projeto", "Conferência com o parecer prévio" e os blocos "Decisões de projeto" de cada etapa; `PARECER.md` |
| i. Dificuldades e soluções | linhas "item i" do DIARIO (ex.: DKMS do VirtualBox, INBOX do Dovecot 2.4, winbind ativo, CRLF nos arquivos do Windows) |

### 4. Scripts de configuração

| VM | Scripts (na ordem) |
|---|---|
| (host) | `topologia/criar-vms.sh` |
| gateway | `gateway/01-ip-lan.sh`, `gateway/02-nat.sh`, `dhcp/01-dhcp.sh` |
| infra | `infra/01-ip-fixo.sh`, `dns/01-dns.sh`, `web/01-web.sh`, `samba/01-samba.sh` |
| mail | `email/01-ip-fixo.sh`, `email/02-email.sh` |
| cliente | `cliente/01-ferramentas.sh` |

## Dicas do enunciado

| Dica | Situação |
|---|---|
| A. VirtualBox, mínimo de 3 VMs com justificativa | 3 servidores + 1 cliente; justificativa em DIARIO "Distribuição dos serviços em 4 VMs" |
| B. Distro Linux pela memória | Debian 13 sem interface gráfica, 512 MB por VM |
| C. Apache, Samba, Postfix/Dovecot, BIND | Os quatro usados |
| D. Git com a estrutura sugerida | `topologia/`, `dns/`, `dhcp/`, `web/`, `email/`, `gateway/`, `wireshark/`, `relatorio/` (mais `samba/`, `infra/` e `cliente/`) |
