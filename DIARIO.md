# Diário do projeto

Registro de cada passo: o que foi feito, comandos, saídas relevantes e problemas encontrados. Alimenta os itens h (justificativas) e i (dificuldades) do relatório.

Como ler: as seções estão em ordem cronológica e descrevem o estado *da época* (caminhos de arquivo e pendências podem ter mudado depois). Quando uma pendência foi resolvida mais adiante, há uma nota "(Resolvido: ...)" apontando onde. Itens marcados "item h" e "item i" foram pro relatório.

## Sumário

| Fase | Seções |
|---|---|
| Preparação | [Início](#2026-11-21-início) · [Etapa 1: VirtualBox](#etapa-1-instalação-do-virtualbox) · [Decisões de projeto](#decisões-de-projeto-2026-11-21) · [Etapa 2: ISO](#etapa-2-download-da-iso) · [Etapa 3: script das VMs](#etapa-3-script-de-criação-das-vms) |
| Gateway e cliente | [Etapa 4: Debian na gateway](#etapa-4-instalação-do-debian-13-na-vm-gateway) · [Etapa 5: gateway (IP, NAT, DHCP)](#etapa-5-configuração-do-gateway) · [Etapa 6: cliente](#etapa-6-vm-cliente) · [Servidores pela LAN](#decisão-servidores-também-instalam-pela-lan) |
| Infra | [Etapa 7: VM infra](#etapa-7-vm-infra) · [Etapa 8: IP fixo e SSH](#etapa-8-ip-fixo-da-infra-e-acesso-por-ssh-em-ponte) · [Reorganização das pastas](#reorganização-das-pastas-alinhar-com-o-pdf) · [Etapa 9: DNS](#etapa-9-dns-bind-na-infra) · [Etapa 10: Web](#etapa-10-web-apache-na-infra) · [Etapa 11: Samba](#etapa-11-samba-smb-na-infra) |
| Mail | [Etapa 12: VM mail](#etapa-12-vm-mail) · [Conferência com o parecer](#conferência-com-o-parecer-prévio) · [Etapa 13: IP fixo](#etapa-13-ip-fixo-da-mail) · [Etapa 14: Postfix e Dovecot](#etapa-14-e-mail-postfix-e-dovecot-na-mail) |
| Capturas e entrega | [Etapa 15: DHCP no Wireshark](#etapa-15-captura-do-dhcp-no-wireshark) · [Etapa 16: DNS, HTTP e e-mail](#etapa-16-capturas-do-dns-http-e-e-mail-no-wireshark) · [Topologia](#topologia) · [Relatório](#relatório) |
| Revisão final | [Etapa 17: revisão final](#etapa-17-revisão-final-2026-11-29) |

## 2026-11-21: início

- Enunciado lido (Projeto de uma Infraestrutura de uma Empresa, Redes de Computadores).
- Repositório criado em `~/codes/cardeal-dere`, branch `main`.
- Estrutura de pastas criada conforme a dica D do enunciado (com `samba/` separada e `gateway/` com a grafia corrigida).
- Pendente: escolher a distro e definir o endereçamento. (Resolvido: ver "Decisões de projeto", logo abaixo.)

## Etapa 1: instalação do VirtualBox

- Máquina host: Arch Linux (Omarchy), kernel `linux-omarchy` 7.2.15-1, com `linux-omarchy-headers` instalado.
- Tentativa 1: `sudo pacman -S virtualbox virtualbox-host-modules-arch`. Erro: `alvo não encontrado: virtualbox-host-modules-arch`.
- Causa: esse pacote de módulos só serve ao kernel `linux` padrão e não está disponível para o `linux-omarchy`.
- Solução: usar o módulo via DKMS, que compila para o kernel em uso: `sudo pacman -S virtualbox virtualbox-host-dkms virtualbox-guest-iso`.
- Verificação: `sudo modprobe vboxdrv && VBoxManage --version` retornou `7.2.22r175245`. Módulo carregado, VirtualBox funcionando.
- Usuário adicionado ao grupo `vboxusers` com `sudo usermod -aG vboxusers $USER` (vale após novo login).
- Dificuldade para o relatório (item i): nome de pacote de módulo do VirtualBox depende do kernel; com kernel customizado, usar DKMS.

## Decisões de projeto (2026-11-21)

### Distro: Debian 13 (trixie) netinst, sem interface gráfica

Obs: a decisão inicial era Debian 12, mas a página oficial de download já entrega a 13.7.0 como estável, então usei a 13 pra não instalar uma versão que já virou oldstable. Os pacotes que preciso são os mesmos.

Justificativa: o enunciado pede Linux por causa de memória, então quanto mais leve melhor. Sem interface gráfica cada VM roda com uns 512 MB de RAM e sobra memória pro meu PC aguentar 4 VMs ligadas ao mesmo tempo. Debian é estável, tem tudo que preciso (BIND, Apache, Samba, Postfix, Dovecot, DHCP) direto nos repositórios e a documentação é farta, então se der erro acho a solução rápido. Ubuntu Server serviria também, mas é mais pesado e vem com snap que eu não preciso pra nada aqui.

### Endereçamento: LAN 192.168.10.0/24

| Máquina | Função | IP |
|---|---|---|
| gateway | Gateway + DHCP | 192.168.10.1 (WAN por NAT) |
| infra | DNS + Web + Samba | 192.168.10.10 |
| mail | Postfix + Dovecot | 192.168.10.20 |
| cliente | testes | DHCP, faixa 192.168.10.100 a 192.168.10.200 |

Justificativa: usei uma rede 192.168.x.x privada e fácil de lembrar, um /24 dá 254 endereços e é mais que suficiente pra uma empresa pequena. Servidores com IP fixo bem baixinho (.1, .10, .20) e a faixa do DHCP lá em cima (.100 a .200), assim nunca bate um IP dinâmico com um de servidor, que é o que o enunciado pede (excluir os IPs dos servidores da faixa). O gateway no .1 é o padrão que todo mundo espera e facilita na hora de debugar. No DNS, www.cardeal.local aponta pro .10 e mail.cardeal.local pro .20.

### Distribuição dos serviços em 4 VMs

O enunciado pede no mínimo 3 VMs e que eu justifique a distribuição.

- **gateway (Gateway + DHCP):** são os dois serviços de borda. O gateway já é a única máquina com duas placas de rede (WAN e LAN), então faz sentido o DHCP morar nela, porque é ela que responde pros clientes na LAN e entrega o próprio IP como gateway padrão.
- **infra (DNS + Web + Samba):** são serviços leves e que não brigam entre si. O DNS fica junto do Web porque os dois são de "nome e página da empresa", e o Samba entra aqui pra não gastar uma VM só pra compartilhar arquivo.
- **mail (Postfix + Dovecot):** separei o e-mail numa VM só dele porque é o serviço mais chato de configurar e mais fácil de quebrar. Se eu errar algo no Postfix, não derruba o DNS e o Web, e ainda fica fácil de capturar o tráfego de e-mail no Wireshark sem ruído de outros serviços.
- **cliente:** VM extra só pra testar tudo como se fosse um funcionário (pegar IP por DHCP, resolver nome, abrir a página, acessar o Samba e mandar e-mail). Não conta nas 3 mínimas, mas sem ela eu não teria como provar que a rede funciona.

## Etapa 2: download da ISO

- ISO escolhida: `debian-13.7.0-amd64-netinst.iso` (756 MB), guardada em `~/VirtualBox ISOs/`, fora do repositório pra não ir pro git.
- Tentativa 1: `wget ...`. Erro: `zsh: command not found: wget`. Solução: usar `curl -L -C - -O <url>`, que já estava instalado (`-C -` retoma o download se cair).
- Download concluído em 13 segundos (média de 55 MB/s).
- Verificação de integridade: o hash SHA256 veio do `SHA256SUMS` oficial do Debian e foi conferido com `sha256sum -c`. Resultado: `debian-13.7.0-amd64-netinst.iso: SUCESSO`.
- SHA256: `a7ef94ac2fb9a7fec454552abd629b7cc9d5155c886165a45649f5ce6167e355`.

## Etapa 3: script de criação das VMs

- Escrito `topologia/criar-vms.sh`, que cria as VMs com `VBoxManage` (uso: `./criar-vms.sh gateway|infra|mail|cliente|todas`). Tem modo simulação: `DRY_RUN=1 ./criar-vms.sh gateway` só mostra os comandos.
- Recursos de cada VM: 1 CPU, 512 MB de RAM, disco VDI de 8 GB, controladora SATA com a ISO do Debian 13 no leitor.
- Rede do gateway: placa 1 NAT (WAN) e placa 2 rede interna `cardeal-lan` (LAN).
- Rede de infra, mail e cliente: placa 1 em `cardeal-lan` e placa 2 NAT temporária.
- Decisão: a netinst baixa os pacotes pela internet durante a instalação, mas os servidores só enxergam a rede interna e o gateway ainda não existe funcionando. Por isso a placa NAT temporária nos servidores, que depois sai com `VBoxManage modifyvm <vm> --nic2 none`, e o tráfego passa a sair pelo gateway (assim o teste de acesso externo prova que o gateway funciona de verdade).
- Simulação testada antes de rodar. Detalhe corrigido: a simulação imprimia "VM criada" mesmo sem criar nada, agora avisa que é simulação.
- Prints pro relatório (item 3b): depois de criar cada VM, abrir Configurações no VirtualBox e tirar print das telas Sistema, Armazenamento e Rede, salvando em `relatorio/`.

### VM gateway criada

- Rodei a simulação (`DRY_RUN=1 ./criar-vms.sh gateway`) e conferi os 7 comandos antes de criar. A última linha confirmou que nada tinha sido criado.
- Rodei `./criar-vms.sh gateway`. Saída: VM registrada (UUID `272c4b2c-a4af-4905-a8b4-8c58f20e1da0`), arquivo de configuração em `~/VirtualBox VMs/gateway/gateway.vbox`, disco criado (UUID `5cb74bb2-a85c-4709-9e2a-029b6ddb87ca`) e a mensagem `VM 'gateway' criada.`
- Conferência do disco com `VBoxManage showmediuminfo`:
  - `Format variant: dynamic default`
  - `Capacity: 8192 MBytes`
  - `Size on disk: 2 MBytes`
- Conclusão: o disco é dinâmico, ocupa 2 MB agora e cresce até 8 GB conforme o Debian gravar dados. Preferi dinâmico porque com 4 VMs o disco fixo reservaria 32 GB de uma vez no SSD, e o desempenho de disco não faz diferença pra esse trabalho.
- Pendente: prints das telas Sistema, Armazenamento e Rede da VM gateway em `relatorio/`. (Resolvido: ver a seção seguinte.)

### Prints da VM gateway (item 3b do relatório)

- Salvos em `relatorio/`:
  - `gateway-sistema-placa-mae.png`: 512 MB de RAM, boot Óptico antes do Disco Rígido, chipset PIIX3, I/O APIC ligado, sem UEFI.
  - `gateway-sistema-processador.png`: 1 CPU, limite de processamento em 100%.
  - `gateway-sistema-aceleracao.png`: virtualização de hardware com Nested Paging.
  - `gateway-armazenamento.png`: disco `gateway.vdi` de 8 GB (dinâmico) e a ISO do Debian.
  - `gateway-armazenamento-controladora.png`: controladora SATA tipo AHCI.
  - `gateway-rede-adaptador1.png` e `gateway-rede-adaptador2.png`.
- O primeiro print de Sistema (`gateway-sistema.png`) foi trocado pelo de Placa-Mãe, que mostra mais configuração. O número de CPUs também foi conferido por `VBoxManage showvminfo` (`cpus=1`).
- Os prints de Placa-Mãe, Processador, Aceleração e controladora SATA saíram primeiro com o popup do app de captura no canto, então foram refeitos e substituídos pelas versões limpas.
- O print da controladora SATA também mostra a seção Áudio: aparece "Habilitar Áudio" marcado, mas com driver "Áudio Nulo", que é o efeito do `--audio-driver none` do script (a VM não tem som de verdade).
- Rede da gateway, conferida na interface e na linha de comando:
  - Adaptador 1: NAT (WAN), MAC `08:00:27:C1:6C:1B`.
  - Adaptador 2: Rede Interna `cardeal-lan` (LAN), MAC `08:00:27:34:DC:DC`.
  - Os dois com placa Intel PRO/1000 MT Desktop (82540EM) e cabo virtual conectado.
- Problema que apareceu: um dos primeiros prints mostrava o Adaptador 1 em Bridge (`enp3s0`), mas era um menu mexido sem salvar, o `VBoxManage showvminfo` mostrava `nic1="nat"`. Print descartado e refeito sem mexer nos menus. Lição pro relatório (item i): conferir o estado real pela linha de comando antes de confiar em print.
- Outro susto: depois de fechar o VirtualBox a VM "sumiu" da interface. Era só a tela de boas-vindas (primeira ferramenta da barra lateral); a lista de VMs fica na segunda. A VM nunca saiu do registro (`VBoxManage list vms`).
- Aviso do VirtualBox "Não foi possível enumerar os dispositivos USB": o grupo `vboxusers` só vale após novo login. Ignorado, USB não é usado no projeto.

## Etapa 4: instalação do Debian 13 na VM gateway

Instalador em modo texto, ligado pelo VirtualBox com a ISO `debian-13.7.0-amd64-netinst.iso`.

Escolhas feitas no instalador:

- Interface de rede primária: `enp0s3` (Adaptador 1, NAT), porque é ela que tem internet pra baixar os pacotes. A `enp0s8` (Adaptador 2) é a rede interna `cardeal-lan`.
- Hostname `gateway` e domínio `cardeal.local`.
- Usuário comum `theus` (senhas não registradas aqui).
- Fuso horário: Rio Grande do Sul.
- Particionamento: "Guided, use entire disk" com "All files in one partition". Resultado: uma partição ext4 de 8,1 GB em `/` e uma swap de 503 MB. Não usei LVM nem criptografia porque só complicariam o laboratório (criptografia pediria senha a cada boot).
- Mirror: Brasil, `deb.debian.org`. Proxy em branco. Pesquisa de uso de pacotes: não.
- Software: só "SSH server" e "standard system utilities". Sem ambiente gráfico e sem "web server" (o Apache vai só na VM infra).
- GRUB instalado em `/dev/sda`.

Depois da instalação:

- Antes de reiniciar, ejetei a ISO com `VBoxManage storageattach gateway --storagectl SATA --port 1 --device 0 --medium emptydrive`. Sem isso a VM voltaria ao instalador, porque o boot do script é Óptico antes do Disco Rígido.
- Primeiro boot pelo disco ok: `Debian GNU/Linux 13 gateway tty1`, kernel `6.12.117+deb13-amd64`.
- `ip -br a`: `enp0s3` UP com `10.0.2.15/24` (DHCP do NAT do VirtualBox) e `enp0s8` DOWN, sem IP.
- `hostname -f`: `gateway.cardeal.local`.
- Evidência: `relatorio/gateway-instalacao-ok.png`.

Mapeamento de interfaces (vale pro resto do trabalho): `enp0s3` = Adaptador 1 = NAT = WAN, `enp0s8` = Adaptador 2 = `cardeal-lan` = LAN.

Problemas e soluções (item i do relatório):

- No campo do login do usuário digitei algo inválido (o nome de usuário precisa começar com letra minúscula). O instalador recusou e, ao voltar, deixou o valor inválido como padrão, então foi preciso digitar o login explicitamente.
- Na tela do GRUB a ordem das opções era diferente do esperado (1 era "Enter device manually" e 2 era `/dev/sda`). Lição: ler a lista antes de responder, em vez de confiar na posição.
- A ISO precisa ser ejetada antes do primeiro reboot, senão o instalador sobe de novo.

## Etapa 5: configuração do gateway

Cada passo vira um script numerado em `gateway/`, com os arquivos de configuração em `gateway/conf/`. Os scripts são mandados pra VM com `scp` e rodados como root.

### Acesso à VM por SSH

- O console da VM não aceita colar texto, então criei um redirecionamento de porta no NAT: `VBoxManage controlvm gateway natpf1 "ssh,tcp,127.0.0.1,2222,,22"` (porta 2222 do meu PC pra porta 22 da VM, só no loopback).
- Entrada: `ssh -p 2222 theus@127.0.0.1`. Envio dos scripts: `scp -P 2222 -r ~/codes/cardeal-dere/gateway theus@127.0.0.1:~/`.
- Como a senha do root foi definida no instalador, o `sudo` não vem instalado. Uso `su -` pra virar root.

### O que o sistema trazia (levantado antes de escrever os scripts)

- Rede gerenciada por `ifupdown`: o `networking` estava ativo e o `systemd-networkd` inativo. A configuração fica em `/etc/network/interfaces` (e em `/etc/network/interfaces.d/`). Só a `enp0s3` estava configurada, por DHCP.
- O `nftables` (1.1.3) já vinha instalado. O `command -v nft` não achou porque `/usr/sbin` não está no PATH do usuário comum. Usarei `nftables` pro NAT.
- DHCP: o `isc-dhcp-server` (4.4.3-P1-8) está no repositório do Debian 13, junto com o `kea-dhcp4-server` e o `dnsmasq`. Escolhi o `isc-dhcp-server` porque o arquivo de configuração é direto e é o mais documentado, o que ajuda a explicar a troca de mensagens DHCP no Wireshark. Apesar de o projeto ISC ter encerrado o desenvolvimento, o pacote continua disponível.

### Passo 1: IP fixo da LAN

- Script `gateway/01-ip-lan.sh` com o arquivo `gateway/conf/enp0s8`: IP `192.168.10.1/24` na `enp0s8`, sem gateway (essa máquina é o gateway). O script copia a configuração pra `/etc/network/interfaces.d/enp0s8` e reinicia só essa interface, sem mexer na `enp0s3` (a sessão SSH não cai).
- Rodei como root: `bash /home/theus/gateway/01-ip-lan.sh`.
- Resultado: `enp0s8 UP 192.168.10.1/24 fe80::a00:27ff:fe34:dcdc/64`. O IPv6 de link local bate com o MAC do Adaptador 2 (`08:00:27:34:DC:DC`), confirmando que a `enp0s8` é a placa da `cardeal-lan`.
- Próximos passos: `02` (roteamento e NAT) e `03` (DHCP).

### Passo 2: roteamento e NAT

- Script `gateway/02-nat.sh` com `gateway/conf/99-ip-forward.conf` e `gateway/conf/nftables.conf`. O script instala o encaminhamento permanente em `/etc/sysctl.d/`, valida as regras com `nft -c` antes de aplicar, copia pra `/etc/nftables.conf`, habilita o serviço `nftables` no boot e carrega as regras.
- Decisões do firewall (justificativas pro relatório):
  - Política padrão `drop` na entrada e no encaminhamento, liberando só o necessário. Assim o que não foi pedido fica fechado.
  - Entrada: loopback, conexões já estabelecidas, ICMP (ping, usado nos testes), SSH na porta 22 (pra continuar administrando a VM), DHCP vindo da LAN (`udp 67` na `enp0s8`) e a resposta do DHCP do NAT do VirtualBox (`udp 67 -> 68`), pra `enp0s3` não perder o IP.
  - Encaminhamento: só da LAN (`enp0s8`) pra WAN (`enp0s3`), mais as respostas de volta. A WAN não consegue iniciar conexão pra dentro da LAN.
  - NAT: `masquerade` na saída pela `enp0s3`, então os clientes da LAN saem pra internet com o IP do gateway.
- Rodei como root: `bash /home/theus/gateway/02-nat.sh`.
- Resultado: `net.ipv4.ip_forward = 1`, serviço `nftables` habilitado (link simbólico criado em `sysinit.target.wants`), e `nft list ruleset` mostrou as tabelas `inet filter` e `ip nat` exatamente como no arquivo, sem erro. A sessão SSH continuou viva depois de aplicar a política `drop`.
- Observação: no meu computador o `nft -c` falhou só por falta de root (`Operation not permitted`), não por sintaxe. Por isso o script faz a checagem como root dentro da VM, antes de instalar as regras.
- Ainda não testado: a saída real dos clientes pra internet, que só dá pra provar quando a VM cliente existir (passo do DHCP e depois o teste ponta a ponta). (Resolvido: provado na Etapa 6, ping no `1.1.1.1` e no `deb.debian.org` a partir da cliente.)

### Passo 3: servidor DHCP

- Script `gateway/03-dhcp.sh` com `gateway/conf/dhcpd.conf` e `gateway/conf/isc-dhcp-server`.
- Parâmetros entregues aos clientes: faixa dinâmica `192.168.10.100` a `192.168.10.200`, máscara `255.255.255.0`, gateway padrão `192.168.10.1`, servidor DNS `192.168.10.10` (a VM infra, que ainda não existe), domínio `cardeal.local` e broadcast `192.168.10.255`.
- Justificativas pro relatório:
  - Faixa lá em cima (.100 a .200) pra nunca colidir com os IPs fixos dos servidores (.1, .10 e .20), como o enunciado pede.
  - Concessão curta (10 minutos de padrão, máximo de 2 horas) pra ver a troca DHCP completa (Discover, Offer, Request, Ack) nas capturas do Wireshark sem esperar horas, e pra testar renovação.
  - Servidor escutando só na `enp0s8` (`INTERFACESv4="enp0s8"`): não faz sentido oferecer DHCP pela WAN, onde já existe o DHCP do NAT do VirtualBox.
  - `authoritative`, porque este é o único servidor DHCP da LAN.
- Detalhe do script: o pacote tenta iniciar o serviço assim que é instalado, mas ainda não existia configuração e a instalação falharia no meio. Pra evitar, o script cria temporariamente `/usr/sbin/policy-rc.d` (que nega o start durante a instalação), configura tudo, valida com `dhcpd -t` e só então liga o serviço. O arquivo é removido ao final (também via `trap`, se der erro no meio).
- Rodei como root: `bash /home/theus/gateway/03-dhcp.sh`.
- Resultado: instalou `isc-dhcp-server` 4.4.3-P1-8 (e as dependências `isc-dhcp-common`, `policycoreutils` e `selinux-utils`). A mensagem `policy-rc.d denied execution of start` confirmou que o bloqueio funcionou. O `dhcpd -t` aceitou a configuração. O serviço ficou `active (running)` rodando `dhcpd -4 -q -cf /etc/dhcp/dhcpd.conf enp0s8`, e o `ss` mostrou `0.0.0.0:67` escutando em UDP.
- Observação: o serviço é gerenciado pelo script LSB do pacote (`/etc/init.d/isc-dhcp-server`), e o systemd cria a unidade automaticamente a partir dele, por isso a mensagem "is not a native service".
- Ainda não testado: a entrega de endereço a um cliente real, que depende de criar a VM cliente. É nela que serão feitas também as capturas de DHCP no Wireshark. (Resolvido: a cliente recebeu `192.168.10.101` na Etapa 6, e a captura está na Etapa 15.)
- Gateway fechado em três passos: IP fixo da LAN, NAT e DHCP.

## Etapa 6: VM cliente

Teste real do gateway: a cliente é instalada só pela LAN, passando pelo DHCP e pelo NAT do gateway.

- Ajustes antes de criar a VM:
  - Problema previsto: o DHCP entregava só o DNS `192.168.10.10` (a VM infra, que ainda não existe), e o instalador do Debian precisa resolver `deb.debian.org`. Solução provisória: entregar também o `1.1.1.1` como segundo DNS (`option domain-name-servers 192.168.10.10, 1.1.1.1;`). O resolvedor tenta o primeiro, espera o tempo estourar e usa o segundo. A ideia é remover o `1.1.1.1` da lista (ou manter só como contingência) quando o BIND da infra estiver respondendo. (Resolvido: ficou como contingência, ver seção "Relatório".)
  - O `criar-vms.sh` ganhou o tipo `lan`: a cliente nasce só com a placa 1 na `cardeal-lan`, sem a placa NAT temporária dos servidores. Assim qualquer acesso dela à internet só pode passar pelo gateway.
  - DHCP reaplicado no gateway com `bash /home/theus/gateway/03-dhcp.sh`: o pacote já estava instalado, só atualizou a configuração e reiniciou o serviço (`active (running)`, escutando em `0.0.0.0:67`).
- VM criada com `./criar-vms.sh cliente` (UUID `8cea7216-00ae-4649-94c7-54c42ddf6e69`, disco `be256f30-00ae-479a-82e1-4fe11f867914`).
- Conferência da rede: `VBoxManage showvminfo cliente --machinereadable` mostrou `nic1="intnet"`, `intnet1="cardeal-lan"` e as placas 2 a 8 em `none`.
- Rede da cliente: Adaptador 1, Rede Interna `cardeal-lan`, MAC `08:00:27:E1:00:DC`, placa Intel PRO/1000 MT Desktop (82540EM). Esse MAC identifica a cliente na captura do DHCP.
- Prints salvos em `relatorio/`: `cliente-sistema-placa-mae.png`, `cliente-sistema-processador.png`, `cliente-sistema-aceleracao.png`, `cliente-armazenamento.png` e `cliente-rede-adaptador1.png`.
- Configuração igual à do gateway (512 MB, 1 CPU, disco dinâmico de 8 GB, controladora SATA AHCI, ISO do Debian 13 no leitor).
- Próximo: ligar a cliente e instalar o Debian pela LAN (a tela de rede do instalador é o primeiro teste do DHCP e do NAT).

### Instalação da cliente pela LAN e teste do gateway

- Instalação do Debian 13 na cliente igual à da gateway (hostname `cliente`, domínio `cardeal.local`, fuso do Rio Grande do Sul, particionamento guiado com uma partição, só SSH server e utilitários padrão, GRUB em `/dev/sda`), mas só com a placa da LAN. Isso transformou a instalação num teste real do gateway.
- Durante o instalador:
  - O instalador achou uma única interface (`enp0s3`), rodou "Configuring the network with DHCP" até 100% e foi direto pra pergunta do hostname. Primeira prova do DHCP.
  - A lista de mirrors brasileiros carregou e os pacotes foram baixados do `deb.debian.org` pela LAN. Prova do NAT e da resolução de nomes.
  - A pergunta do domínio veio vazia. Eu esperava que viesse preenchida pelo DHCP, mas o instalador não usa o valor do DHCP pra pré-preencher essa pergunta (o domínio chegou, como mostra o `resolv.conf` abaixo). Digitei `cardeal.local`.
- Depois da instalação, na cliente: `ip -br a; ip r; cat /etc/resolv.conf` e `ping -c 2 192.168.10.1; ping -c 2 1.1.1.1; ping -c 2 deb.debian.org`.
- Resultado do DHCP: IP `192.168.10.101/24` na `enp0s3` (dentro da faixa .100 a .200), rota padrão `default via 192.168.10.1` (`proto dhcp`), `domain cardeal.local` e `nameserver 192.168.10.10` seguido de `nameserver 1.1.1.1`. O `resolv.conf` indica "Generated by dhcpcd": o cliente DHCP do Debian 13 é o `dhcpcd`, não o do ISC.
- Resultado dos pings:
  - `192.168.10.1` (gateway): 0% de perda, ~0,2 ms.
  - `1.1.1.1` (internet por IP): 0% de perda, ~40 ms, provando o NAT, já que a cliente só tem a placa da LAN.
  - `deb.debian.org` (internet por nome): resolveu pra `debian.map.fastlydns.net` e respondeu, 0% de perda.
- Sobre o tempo do ping por nome: os dois primeiros pings levaram ~1 s e o terceiro 3,1 s. A diferença (~2 s) é o sistema esperando o DNS `192.168.10.10`, que ainda não existe, estourar o tempo antes de cair no `1.1.1.1`. Isso confirma que o DNS provisório funciona como fallback. Quando o BIND da infra subir, esse atraso some.
- Evidência: `relatorio/cliente-testes-rede.png`.
- Conclusão: DHCP, roteamento e NAT do gateway comprovados com um cliente real. Ainda falta capturar o tráfego com o Wireshark (a cliente tem o MAC `08:00:27:E1:00:DC`) e provar a LAN com os serviços (DNS, web, Samba, e-mail).

## Decisão: servidores também instalam pela LAN

Antes eu tinha planejado dar uma placa NAT temporária pra infra e a mail só pra instalar pacotes e depois tirar. Mudei de ideia depois que a cliente instalou pela LAN de primeira.

Justificativa: instalar pela LAN deixa a topologia final igual à que eu mostro no relatório, com só o gateway tendo saída pra internet. Com a placa NAT temporária eu teria um diagrama de "como instalou" e outro de "como ficou", e mais um passo pra lembrar de tirar a placa depois. Também vira mais um teste de graça do gateway (DHCP, NAT e DNS), que já tinha sido provado com a cliente. O único risco é depender do gateway estar ligado na hora de instalar, mas ele está funcionando e provado.

Mudanças no `topologia/criar-vms.sh`: o tipo `servidor` (rede interna mais NAT temporária) foi removido. Agora existem só dois tipos: `gateway` (placa 1 NAT mais placa 2 na `cardeal-lan`) e `lan` (só a placa 1 na `cardeal-lan`), usado por infra, mail e cliente.

Como fica o IP fixo: cada servidor pega um IP do DHCP (faixa .100 a .200) só pra instalar, e logo depois o script de cada serviço fixa o endereço (infra `192.168.10.10`, mail `192.168.10.20`). Como o DHCP não distribui .10 nem .20, a troca não dá conflito.

## Etapa 7: VM infra

A infra vai hospedar DNS, Web e Samba (os três são leves e não brigam entre si).

- VM criada com `./criar-vms.sh infra` (UUID `8a749730-6d15-4385-b2f0-4567141fd251`, disco `2df47751-0f58-4a1f-bdf6-8e703d3b5cd1`).
- Conferência da rede: `VBoxManage showvminfo infra --machinereadable` mostrou `nic1="intnet"`, `intnet1="cardeal-lan"` e as placas 2 a 8 em `none`. Instala pela LAN, passando pelo gateway.
- Rede: Adaptador 1, Rede Interna `cardeal-lan`, MAC `08:00:27:A3:45:A3`, placa Intel PRO/1000 MT Desktop (82540EM).
- Mesma configuração das outras VMs: 512 MB, 1 CPU, disco dinâmico de 8 GB, controladora SATA AHCI, ISO do Debian 13 no leitor.
- Prints em `relatorio/`: `infra-sistema-placa-mae.png`, `infra-sistema-processador.png`, `infra-sistema-aceleracao.png`, `infra-armazenamento.png` e `infra-rede-adaptador1.png`.
- Próximo: instalar o Debian, depois fixar o IP `192.168.10.10` e configurar DNS, Web e Samba.

### Instalação da infra pela LAN

- Instalação do Debian 13 igual à da cliente (hostname `infra`, domínio `cardeal.local`, fuso do Rio Grande do Sul, particionamento guiado com uma partição, só SSH server e utilitários padrão, GRUB em `/dev/sda`), toda pela LAN, passando pelo gateway.
- Dessa vez o instalador abriu na interface azul (modo "Low memory mode", por causa dos 512 MB de RAM) em vez da de texto simples. As perguntas e as respostas são as mesmas, só muda a navegação (Tab e Enter). A moldura da interface saiu com caracteres estranhos no console da VM, que é só um problema de desenho do console e não afeta a instalação.
- Antes de reiniciar, ejetei a ISO: `VBoxManage storageattach infra --storagectl SATA --port 1 --device 0 --medium emptydrive`.
- Conferência depois do primeiro boot, na infra:
  - `systemctl is-active ssh`: `active` (SSH server instalado).
  - `ip -br a`: `enp0s3` UP com `192.168.10.103/24`, IP do DHCP do gateway (faixa .100 a .200).
  - `hostname -f`: `infra.cardeal.local`.
  - `dpkg -l | grep -ciE 'xorg|gdm3|lightdm|sddm|gnome-shell|xfce4'`: `0`, nenhum pacote de interface gráfica.
  - `free -m`: 109 MB usados de 464 MB, 354 MB disponíveis.
- Erro meu (corrigido): usei `systemctl get-default` como teste de "sem ambiente gráfico" e esperava `multi-user.target`, mas veio `graphical.target`. No Debian esse é o alvo padrão mesmo sem desktop instalado, então o teste certo é procurar os pacotes gráficos. Lição pro relatório: conferir o fato direto em vez de confiar num indicador indireto.
- Evidência: `relatorio/infra-instalacao-ok.png`.
- Próximo: fixar o IP `192.168.10.10` e configurar DNS (BIND), Web (Apache) e Samba, um serviço por vez.

## Etapa 8: IP fixo da infra e acesso por SSH em ponte

### Acesso por SSH à infra

- A infra fica só na rede interna, então não tem redirecionamento de porta como a gateway. Em vez de abrir outra porta no VirtualBox, uso a gateway como ponte (ProxyJump do OpenSSH). Acrescentei ao `~/.ssh/config`:
  - `Host gateway`: `HostName 127.0.0.1`, `Port 2222`, `User theus`.
  - `Host infra`: `HostName 192.168.10.10` (começou em `192.168.10.103`, o IP do DHCP), `User theus`, `ProxyJump gateway`.
- Com isso `ssh infra` e `scp -r ~/codes/cardeal-dere/infra infra:~/` funcionam direto do meu PC, passando pela gateway. Evita digitar comandos na janela da VM (o console não aceita colar).
- Na primeira conexão aparece "<no hostip for proxy command>", que é normal quando se passa por uma ponte.

### IP fixo 192.168.10.10

- Script `infra/01-ip-fixo.sh` com `infra/conf/interfaces` (IP `192.168.10.10/24`, gateway `192.168.10.1`) e `infra/conf/resolv.conf` (`search cardeal.local` e `nameserver 1.1.1.1`).
- Cuidado de projeto: trocar o IP derruba a minha própria sessão SSH (entrei pelo IP antigo). Se o script fizesse `ifdown` e `ifup` direto, a conexão cairia no meio e o `ifup` poderia morrer junto com a sessão, deixando a máquina sem rede. Por isso o script agenda a troca em segundo plano com `systemd-run --on-active=3` (unidade `troca-ip-infra`), e eu reconecto no IP novo.
- Ordem da troca, importante: `ifdown` com a configuração antiga ainda no lugar (solta o IP do DHCP direito), instala a configuração nova de rede, `ifup` com o IP fixo e só no fim instala o `resolv.conf` (se fosse antes, o cliente DHCP apagaria).
- Rodei como root: `bash /home/theus/infra/01-ip-fixo.sh`. A sessão caiu por timeout, como previsto. Reconectei em `192.168.10.10`. O aviso da chave do host mostrou que ela é a mesma do endereço antigo (`known by ... 192.168.10.103`), então é a mesma máquina com outro IP.
- Conferência na infra (`ip -br a; ip r; cat /etc/resolv.conf`):
  - `enp0s3 UP 192.168.10.10/24` (sem IPv6 de link local, porque o arquivo novo não tem `inet6 auto`).
  - `default via 192.168.10.1 dev enp0s3 onlink` (sem `proto dhcp`, confirmando o IP fixo).
  - `resolv.conf` com `search cardeal.local` e `nameserver 1.1.1.1`.
- DNS provisório: a infra usa o `1.1.1.1` até o BIND subir. Quando o BIND estiver funcionando, o `resolv.conf` dela passa a apontar pra ela mesma.
- Teste de internet pela LAN a partir da infra (`ping -c 2 192.168.10.1; ping -c 2 deb.debian.org`): o gateway respondeu em ~0,2 ms e `deb.debian.org` resolveu (`debian.map.fastlydns.net`) e respondeu em ~33 ms, 0% de perda nos dois. Diferente da cliente, não houve atraso de ~2 s na resolução, porque o `resolv.conf` da infra só tem o `1.1.1.1` (não lista o `192.168.10.10`, que é ela mesma e ainda não tinha DNS).

## Reorganização das pastas (alinhar com o PDF)

- A dica D do PDF sugere uma pasta por serviço, incluindo `dhcp/`, mas eu tinha colocado os arquivos do DHCP em `gateway/` (porque o serviço roda na VM gateway), e a pasta `dhcp/` ficou vazia. Mudei pra bater com a estrutura sugerida:
  - `gateway/03-dhcp.sh` virou `dhcp/01-dhcp.sh`.
  - `gateway/conf/dhcpd.conf` e `gateway/conf/isc-dhcp-server` foram pra `dhcp/conf/`.
- `gateway/` ficou só com o IP da LAN e o NAT. A VM gateway continua rodando os dois: na VM, a pasta `dhcp/` precisa ser enviada com `scp` (`/home/theus/dhcp/01-dhcp.sh`) se eu rodar o DHCP de novo.
- As seções anteriores deste diário citam os caminhos antigos porque descrevem o que foi feito na época. O histórico do git acompanhou a mudança de nome dos arquivos.
- Criei também a pasta `infra/`, que não está no exemplo do PDF, pro script do IP fixo da VM infra (o IP é da máquina, não de um serviço em particular).
- O README foi atualizado com a estrutura real e a tabela de máquinas e serviços.

## Etapa 9: DNS (BIND) na infra

- Script `dns/01-dns.sh` com cinco arquivos em `dns/conf/`: `named.conf.options`, `named.conf.local`, `db.cardeal.local` (zona direta), `db.192.168.10` (zona reversa) e `resolv.conf`.
- Decisões de projeto (justificativas pro relatório):
  - `www` e `mail` como registros `A` (não `CNAME`): o enunciado pede que o DNS indique os endereços IP dos servidores, e a resposta com o IP fica direta na captura do Wireshark.
  - Também tem `ns1`, `gateway` e `infra`, o registro MX (`10 mail.cardeal.local.`) e a zona reversa, útil pro e-mail e pras capturas.
  - `forwarders { 1.1.1.1; }`: o que não é da zona `cardeal.local` vai pra fora, então a LAN continua resolvendo nomes da internet.
  - `allow-query` e `allow-recursion` só pra `127.0.0.1` e `192.168.10.0/24`, pro DNS não responder a qualquer um. Escuta só no loopback e no `192.168.10.10`, com IPv6 desligado.
  - O script só troca o `resolv.conf` da infra pra apontar pra ela mesma se o `dig` provar que o BIND respondeu `192.168.10.10` pra `www.cardeal.local`. Assim um erro não deixa a máquina sem DNS.
- Rodei: `scp -r ~/codes/cardeal-dere/dns infra:~/`, `ssh infra`, `su -` e `bash /home/theus/dns/01-dns.sh`.
- Instalou `bind9`, `bind9-utils` e `dns-root-data` (o `bind9-dnsutils` já estava). `named-checkconf` passou, as duas zonas carregaram (serial `2026112101`, OK) e o `named` ficou `active (running)`, habilitado no boot.
- Testes do script, todos certos: `www.cardeal.local` = `192.168.10.10`, `mail.cardeal.local` = `192.168.10.20`, MX = `10 mail.cardeal.local.`, reverso do `192.168.10.20` = `mail.cardeal.local.` e `deb.debian.org` resolvido via forwarder (`debian.map.fastlydns.net` e IPs reais).
- No log do `named` aparecem mensagens `network unreachable resolving './NS/IN': 2001:...`: é o BIND tentando falar com servidores raiz por IPv6, que essa rede não tem. Não atrapalha, ele cai pro IPv4 (o `deb.debian.org` resolveu). Se incomodar, dá pra forçar IPv4 com `-4` em `/etc/default/named`. (O laboratório Docker da Etapa 17 já sobe o BIND com `named -4`.)
- Teste a partir da cliente (entrei por `ssh cliente`, usando a gateway como ponte, com `Host cliente` no `~/.ssh/config` apontando pro `192.168.10.101`): `getent hosts www.cardeal.local mail.cardeal.local deb.debian.org` respondeu `192.168.10.10 www.cardeal.local`, `192.168.10.20 mail.cardeal.local` e os endereços do `deb.debian.org` pelo forwarder. A resposta veio na hora, sem o atraso de ~2 s que a cliente tinha antes, porque o primeiro DNS que o DHCP entrega (`192.168.10.10`) agora existe. O DNS está provado pra LAN.
- Detalhe: o `deb.debian.org` apareceu só com endereços IPv6 porque o `getent` prefere IPv6 quando existe resposta. A rede não tem saída IPv6, mas programas como o `curl` e o `apt` caem sozinhos pro IPv4.
- Pendente: tirar o `1.1.1.1` da lista de DNS do DHCP, já que agora o BIND da infra faz o encaminhamento. E a captura do Wireshark da consulta DNS. (Resolvido: o `1.1.1.1` ficou de propósito como DNS de contingência, decisão na seção "Relatório"; a captura do DNS está na Etapa 16.)

## Etapa 10: Web (Apache) na infra

- Script `web/01-web.sh` com `web/conf/cardeal.conf` (site) e `web/site/index.html` (página da empresa).
- Decisões de projeto (justificativas pro relatório):
  - Site próprio (`VirtualHost`) com `ServerName www.cardeal.local` e `ServerAlias infra.cardeal.local`, em vez de editar a página padrão do Apache. Fica mais limpo de explicar e de refazer.
  - Página padrão (`000-default`) desativada, pra quem acessa pelo IP também cair na página da Cardeal.
  - Logs separados do site (`cardeal-access.log` e `cardeal-error.log`), que servem de evidência de quem acessou a página na hora do teste.
  - A infra tem IP estático (`192.168.10.10`), como o enunciado pede pro servidor Web, e o acesso é por `www.cardeal.local` (resolvido pelo BIND).
- Rodei: `scp -r ~/codes/cardeal-dere/web infra:~/`, `ssh infra`, `su -` e `bash /home/theus/web/01-web.sh`.
- Instalou `apache2` 2.4.71 e o `curl` (mais 18 dependências). O pacote ativou o site `000-default` na instalação e o script desativou e ativou o `cardeal`, nessa ordem. `apache2ctl configtest` deu `Syntax OK`.
- Resultado: `apache2` `active (running)` e habilitado no boot, escutando em `0.0.0.0:80`. `curl -sI http://www.cardeal.local` retornou `HTTP/1.1 200 OK`, `Server: Apache/2.4.71 (Debian)`, `Content-Type: text/html` e `Content-Length: 983`. O `curl -s` mostrou o começo da página (`<!DOCTYPE html>`, título `Cardeal Ltda`).
- Observação: o `curl` rodado na própria infra já resolve o nome pelo BIND dela mesma (o `resolv.conf` aponta pra `192.168.10.10`), então isso também confirma que o DNS e o Web trabalham juntos.
- Teste a partir da cliente (`ssh cliente`): o primeiro `curl -s http://www.cardeal.local | grep -i '<title>'` falhou com `curl: command not found`, porque eu tinha instalado o `curl` só na infra. Instalei na cliente como root: `apt-get install -y curl bind9-dnsutils` (o `bind9-dnsutils` já estava instalado). O `curl` rodado de novo respondeu `<title>Cardeal Ltda</title>`. Prova que, pela LAN, a cliente resolve `www.cardeal.local` pelo BIND e acessa a página no Apache da infra.
- Lição pro relatório (item i): as ferramentas de teste precisam estar instaladas também no cliente. Pra manter tudo reproduzível e entregar no item 4 (todos os scripts), as ferramentas da cliente (`curl`, `dig`, cliente do Samba, cliente de e-mail) vão ser reunidas num script `cliente/01-ferramentas.sh` mais adiante. (Resolvido: o script existe e instala `curl`, `bind9-dnsutils` e `smbclient`; o próprio `curl` faz o papel de cliente de e-mail, falando SMTP, IMAP e POP3.)
- Esse acesso (cliente pedindo `www.cardeal.local`) é exatamente o que vai virar a captura do Wireshark: consulta DNS, handshake TCP e o GET.

## Etapa 11: Samba (SMB) na infra

- Script `samba/01-samba.sh` com `samba/conf/smb.conf`. O script instala o Samba, cria o grupo `cardeal` e os usuários `joao` e `matheus`, cria a pasta `/srv/samba/empresa`, valida a configuração com `testparm`, cadastra os usuários no Samba e liga o serviço.
- Decisões de projeto (justificativas pro relatório):
  - Uma pasta `empresa` acessada só com usuário e senha, pros funcionários. É o caso mais realista e mostra autenticação, em vez de uma pasta pública sem senha. Atende o enunciado: servidor de arquivos pela rede usando o protocolo SMB (alternativa ao FTP).
  - Usuários `joao` e `matheus`, do grupo `cardeal`, sem pasta pessoal e com shell `nologin`: existem só pra acessar a pasta, não pra entrar na infra por SSH.
  - Pasta com `setgid` (modo 2770, dono `root`, grupo `cardeal`) e `force group = cardeal`, pro que um usuário cria o outro conseguir editar.
  - Só SMB direto sobre TCP (porta 445), sem NetBIOS (`disable netbios = yes`), com protocolo mínimo SMB2. Na captura do Wireshark fica um tráfego limpo e moderno, e fecha as portas 137 a 139.
  - Escuta só no loopback e na LAN (`interfaces` e `bind interfaces only`), com `hosts allow` pra `127.0.0.1` e `192.168.10.0/24` e `hosts deny = ALL`. Visitante sem senha é recusado (`map to guest = Never`).
  - As senhas do Samba são digitadas na hora pelo terminal (`smbpasswd -a`), pra não ficarem no repositório.
- Rodei: `scp -r ~/codes/cardeal-dere/samba infra:~/`, `ssh infra`, `su -` e `bash /home/theus/samba/01-samba.sh`.
- Resultado: `smbd` `active (running)` ("ready to serve connections"), habilitado no boot. Porta 445 escutando só em `127.0.0.1`, `192.168.10.10` e `::1`. `pdbedit -L` listou `joao:1001` e `matheus:1002`. Pasta `drwxrws--- root cardeal` com `LEIA-ME.txt` (`-rw-rw----`).
- Observação sobre o `apt`: instalou 71 pacotes (164 MB), porque o Samba traz por recomendação o `winbind` e o `samba-ad-dc`, que o projeto não usa. O `winbind` também acrescentou `winbind` no `/etc/nsswitch.conf`. Não atrapalhou (o `smbd` subiu normal), mas dava pra ter feito uma instalação mais enxuta com `--no-install-recommends`. Lição pro relatório (item i).
- Conferência dos serviços extras na infra (`systemctl is-active samba-ad-dc winbind nmbd`): `samba-ad-dc` inativo, `nmbd` inativo (o script já desligava) e `winbind` ATIVO. O winbind veio junto no pacote, não faz nada num servidor autônomo e gastava memória numa VM de 464 MB. Desliguei na hora com `systemctl disable --now winbind` e corrigi o script pra ele desligar `nmbd` e `winbind` juntos, assim a configuração fica reproduzível e não depende de comando digitado à mão. Lição pro relatório (item i): conferir o que o pacote deixou rodando, em vez de supor.
- Testes a partir da cliente (como root, com o `smbclient` instalado por `apt-get install -y smbclient`, que trouxe 27 pacotes):
  - `smbclient //infra.cardeal.local/empresa -U joao -c 'ls'` com a senha certa: listou `LEIA-ME.txt` (54 bytes). Prova DNS (`infra.cardeal.local`) e autenticação SMB funcionando juntos.
  - Mesma consulta com senha errada: `session setup failed: NT_STATUS_LOGON_FAILURE`.
  - Visitante sem senha (`-N`): apareceu `Anonymous login successful`, mas logo depois `tree connect failed: NT_STATUS_ACCESS_DENIED`. A primeira mensagem só diz que o cliente abriu uma sessão anônima de negociação com o servidor, o que o Samba aceita. O acesso à pasta é que foi negado, que é o que importa: sem senha, nada da `empresa` é visível (`map to guest = Never` e `valid users = @cardeal`).
  - Escrita: o `joao` enviou `joao.txt` (17 bytes) com `put`. O `matheus` listou a pasta, viu o `joao.txt` e baixou com `get`; o `cat` mostrou `criado pelo joao`. Confirma a escrita e o compartilhamento entre os usuários do grupo `cardeal` (`setgid` e `force group`).
- Evidência: `relatorio/cliente-testes-samba.png`.
- Samba comprovado de ponta a ponta, com autenticação.

## Etapa 12: VM mail

A mail vai hospedar o e-mail (Postfix pra envio e Dovecot pra leitura), numa VM separada da infra.

- Justificativa pra ser uma VM só dela (item da distribuição dos serviços): é o serviço mais chato de configurar e mais fácil de quebrar. Se eu errar algo no Postfix, não derruba o DNS, o Web nem o Samba. E o tráfego de e-mail fica isolado, o que deixa a captura do Wireshark limpa.
- VM criada com `./criar-vms.sh mail` (UUID `deb937d5-8468-4c77-b38e-66e8246d969a`, disco `432a0f9d-6589-4c6f-978a-02ce62309da8`).
- Conferência da rede: `VBoxManage showvminfo mail --machinereadable` mostrou `nic1="intnet"`, `intnet1="cardeal-lan"` e as placas 2 a 8 em `none`. Instala pela LAN, passando pelo gateway.
- Rede: Adaptador 1, Rede Interna `cardeal-lan`, MAC `08:00:27:EE:35:AC`, placa Intel PRO/1000 MT Desktop (82540EM).
- Mesma configuração das outras VMs: 512 MB, 1 CPU, disco dinâmico de 8 GB, controladora SATA AHCI, ISO do Debian 13 no leitor.
- Prints em `relatorio/`: `mail-sistema-placa-mae.png`, `mail-sistema-processador.png`, `mail-sistema-aceleracao.png`, `mail-armazenamento.png` e `mail-rede-adaptador1.png`.
- Plano: instalar o Debian com só SSH server e utilitários padrão (nenhum servidor de e-mail marcado no instalador, o Postfix e o Dovecot entram por script pra ficar reproduzível), depois fixar o IP `192.168.10.20` (o que o DNS já promete pra `mail.cardeal.local`) e então configurar o e-mail.

## Conferência com o parecer prévio

Comparei o que foi feito com o parecer prévio (João Godinho e Matheus Persch). Dos 10 passos do plano, 8 conferem e 2 tiveram desvio, explicados abaixo. O parecer é um plano, então é normal a execução ajustar alguma coisa, desde que fique claro o porquê.

### O que confere

- VMs: três de servidor (gateway, infra e mail) mais uma cliente, rede interna `cardeal-lan` e gateway com duas placas (interna e NAT).
- DHCP (`isc-dhcp-server`) na gateway, com a faixa `192.168.10.100` a `192.168.10.200`, máscara `255.255.255.0`, gateway `192.168.10.1` e DNS, com os servidores em IP fixo fora da faixa.
- Apache e Samba juntos na VM de conteúdo (infra), com IP fixo `192.168.10.10`.
- DNS com a zona `cardeal.local`, os registros `www` e `mail` e o MX apontando pro servidor de e-mail.
- Teste pelo cliente: IP por DHCP, nomes resolvidos, página aberta e arquivos acessados, tudo provado. Falta trocar e-mail entre dois usuários.

### Desvio 1: nftables no lugar do iptables

O parecer falava em roteamento e NAT com `iptables`, mas usei `nftables`. Justificativa: o `nftables` é o substituto moderno do `iptables` e é o padrão do Debian 13, que nem traz o `iptables` instalado. O resultado é o mesmo (roteamento da LAN pra WAN e mascaramento do NAT), e as regras ficam num arquivo único e legível, fácil de versionar no git.

### Desvio 2: DNS na infra e não na gateway

O parecer colocava o BIND9 na VM de gateway, mas coloquei na infra, junto com o Apache e o Samba. Mantive assim por estes motivos:

- A gateway é a porta de entrada e saída de toda a rede, então prefiro que ela faça só o trabalho de borda (rotear, NAT e DHCP). Quanto menos serviço nela, menos risco: um erro de configuração no BIND não derruba o roteamento nem o DHCP, e a rede inteira continua de pé.
- Memória: as VMs têm só 512 MB. A infra tinha 354 MB livres depois de instalada, bastante pra DNS, Web e Samba juntos.
- O DNS faz sentido junto do Web: o `www.cardeal.local` aponta pra própria infra, então os nomes e o conteúdo da empresa ficam na mesma máquina.
- Não muda nada de protocolo nem de funcionalidade. O DHCP continua entregando o servidor DNS aos clientes, só que o endereço é `192.168.10.10` (infra) em vez de `192.168.10.1`.
- Já está funcionando e provado: a cliente resolveu `www.cardeal.local`, `mail.cardeal.local` e nomes da internet pelo BIND da infra.

Contrapartida (pra ser honesto no relatório): se a infra cair, perde DNS, Web e Samba juntos. Pra um laboratório isso é aceitável, e a gateway continua roteando normalmente.

### Pendências que o parecer ainda pede

- E-mail na VM mail (Postfix e Dovecot) com contas `usuario@cardeal.local`. Vou criar `joao@cardeal.local` e `matheus@cardeal.local`, os mesmos nomes do Samba e os dois autores do parecer, e testar a troca de e-mail entre os dois.
- Capturas no Wireshark (DHCP, DNS, HTTP e e-mail) e análise.
- Relatório, com a topologia e as justificativas.
- Tirar o `1.1.1.1` da lista de DNS do DHCP, já que o BIND da infra faz o encaminhamento.

(Resolvido: o e-mail foi feito nas Etapas 13 e 14, as capturas nas Etapas 15 e 16 e o relatório na seção "Relatório". O `1.1.1.1` ficou como contingência, decisão explicada na seção "Relatório". O parecer também foi transcrito em `PARECER.md`, com uma tabela do que ficou de cada passo.)

### Instalação da mail pela LAN

- Instalação do Debian 13 igual à da infra (hostname `mail`, domínio `cardeal.local`, fuso do Rio Grande do Sul, particionamento guiado com uma partição, só SSH server e utilitários padrão, GRUB em `/dev/sda`), toda pela LAN, passando pelo gateway. Nenhum servidor de e-mail foi marcado no instalador: o Postfix e o Dovecot entram por script, pra ficar reproduzível.
- Na tela do GRUB conferi o identificador do disco (`VB432a0f9d-...`), que bate com o UUID do disco criado pelo script (`432a0f9d-...`), então era o disco certo.
- Antes de reiniciar, ejetei a ISO: `VBoxManage storageattach mail --storagectl SATA --port 1 --device 0 --medium emptydrive`.
- Conferência depois do primeiro boot, na mail:
  - `systemctl is-active ssh`: `active`.
  - `ip -br a`: `enp0s3` UP com `192.168.10.105/24`, IP do DHCP do gateway.
  - `hostname -f`: `mail.cardeal.local`.
  - pacotes de interface gráfica: `0`.
  - `free -m`: 113 MB usados de 464 MB, 350 MB disponíveis.
- No primeiro login digitei a senha errada (`Login incorrect`) e o segundo funcionou. Só erro de digitação.
- Evidência: `relatorio/mail-instalacao-ok.png`.
- Próximo: fixar o IP `192.168.10.20` (o que o DNS já promete pra `mail.cardeal.local`), e depois configurar Postfix e Dovecot.

## Etapa 13: IP fixo da mail

- Script `email/01-ip-fixo.sh` com `email/conf/interfaces` (IP `192.168.10.20/24`, gateway `192.168.10.1`) e `email/conf/resolv.conf` (`search cardeal.local` e `nameserver 192.168.10.10`).
- Mesmo cuidado da infra: trocar o IP derruba a sessão SSH, então a troca é agendada em segundo plano com `systemd-run` (unidade `troca-ip-mail`) e eu reconecto no IP novo. Ordem da troca: `ifdown` com a configuração antiga, instala a configuração nova, `ifup`, e só no fim o `resolv.conf`.
- Diferença em relação à infra: o `resolv.conf` da mail já aponta pro BIND da infra (`192.168.10.10`), porque o DNS agora existe.
- Acesso por SSH: acrescentei `Host mail` ao `~/.ssh/config` (`ProxyJump gateway`), começando em `192.168.10.105` (IP do DHCP) e depois trocado pra `192.168.10.20`.
- Rodei: `scp -r ~/codes/cardeal-dere/email mail:~/`, `ssh mail`, `su -` e `bash /home/theus/email/01-ip-fixo.sh`. A sessão caiu, como previsto, e reconectei em `192.168.10.20`. A chave do host é a mesma do endereço antigo (`known by ... 192.168.10.105`).
- Conferência na mail (`ip -br a; ip r; cat /etc/resolv.conf; getent hosts www.cardeal.local`): `enp0s3 UP 192.168.10.20/24`, `default via 192.168.10.1 dev enp0s3 onlink`, `resolv.conf` com `nameserver 192.168.10.10` e `192.168.10.10 www.cardeal.local` resolvido pelo BIND da infra.
- Próximo: configurar o e-mail (Postfix pra envio e Dovecot pra leitura) com as contas `joao@cardeal.local` e `matheus@cardeal.local`.

## Etapa 14: e-mail (Postfix e Dovecot) na mail

- Script `email/02-email.sh` com `email/conf/postfix-ajustes.conf` (ajustes do Postfix, um por linha) e `email/conf/99-cardeal.conf` (Dovecot). O script instala os pacotes, cria as contas `joao` e `matheus`, aplica os ajustes, valida a sintaxe e reinicia os serviços.
- Decisões de projeto (justificativas pro relatório):
  - Contas `joao@cardeal.local` e `matheus@cardeal.local`, que são usuários do sistema da mail, sem login no sistema (shell `nologin`) e com pasta pessoal. O parecer pede `usuario@cardeal.local` e a troca de e-mail entre dois usuários, e os nomes são os mesmos do Samba e os dois autores do parecer. As senhas são digitadas na hora (`passwd`), não ficam no repositório.
  - Formato Maildir (um arquivo por mensagem, em `~/Maildir`): simples e fácil de conferir na prática.
  - Postfix ajustado com `postconf -e` em cima do `main.cf` padrão do Debian, em vez de reescrever o arquivo inteiro. Assim funciona com qualquer versão do pacote. `mynetworks` inclui só a própria máquina e a LAN `192.168.10.0/24`, então só a LAN pode mandar e-mail por ali.
  - Dovecot com IMAP (porta 143) e POP3 (porta 110), como o parecer pede (IMAP/POP3), autenticando com a senha dos usuários do sistema (PAM).
  - Sem TLS e com senha em texto puro, só no laboratório, de propósito: é o que deixa o SMTP e o IMAP legíveis no Wireshark, que o enunciado pede pra analisar (inclusive qual parte iniciou a comunicação). Contrapartida de segurança: em produção seria obrigatório usar TLS.
  - O Debian 13 traz o Dovecot 2.4.1, cuja configuração mudou bastante em relação à 2.3 que aparece na maioria dos tutoriais (blocos como `protocols { imap = yes }`, `mail_driver` e `mail_path` no lugar de `mail_location`, `passdb pam { }`, `auth_allow_cleartext` no lugar de `disable_plaintext_auth`). Conferi a sintaxe na documentação oficial da 2.4.1 antes de escrever.
- Rodei: `scp -r ~/codes/cardeal-dere/email mail:~/`, `ssh mail`, `su -` e `bash /home/theus/email/02-email.sh`.
- Resultado: instalou o Postfix 3.10.13 e o Dovecot 2.4.1 (com `dovecot-imapd`, `dovecot-pop3d` e dependências). As duas senhas foram aceitas. `postfix check` e `doveconf -n` passaram. Postfix `active (running)` na porta 25, Dovecot `active (running)` ("starting up for imap, pop3") nas portas 110 e 143. O Dovecot também escuta em IPv6 (`[::]`), o Postfix ficou só em IPv4 (`inet_protocols = ipv4`); a rede não tem IPv6, então não atrapalha.
- Teste local do script: o `sendmail` mandou uma mensagem de `joao@cardeal.local` pra `matheus@cardeal.local`, e apareceu um arquivo em `/home/matheus/Maildir/new`, provando que o Postfix entregou na caixa.
- Durante a instalação o Postfix mostrou `WARNING: /etc/aliases exists, but does not have a root alias`. É só um aviso do instalador, o `root` não tem apelido pra receber e-mail do sistema, e o projeto não precisa disso.
- Evidência: `relatorio/mail-servicos-ok.png`.
- Teste a partir da cliente (`ssh cliente`, com o `curl`, que fala SMTP e IMAP sem instalar nada):
  - Envio por SMTP: `curl --url smtp://mail.cardeal.local --mail-from joao@cardeal.local --mail-rcpt matheus@cardeal.local --upload-file /tmp/msg.txt` funcionou sem pedir senha, porque o Postfix aceita qualquer máquina da LAN (`mynetworks`). Ou seja, o envio é liberado por origem (rede) e a leitura é protegida por usuário e senha.
  - Leitura por IMAP: `curl --url imap://mail.cardeal.local/INBOX -u matheus -X 'SEARCH ALL'` devolveu `* SEARCH 1 2 3 4` e `curl --url 'imap://mail.cardeal.local/INBOX;UID=2' -u matheus` mostrou a mensagem inteira: `From: joao@cardeal.local`, `To: matheus@cardeal.local`, `Subject: oi matheus` e o texto enviado. O cabeçalho `Received: from msg.txt (unknown [192.168.10.101]) by mail.cardeal.local (Postfix) with ESMTP` prova o caminho (o `msg.txt` é só o nome com que o `curl` se apresentou ao servidor, detalhe cosmético).
- E-mail comprovado de ponta a ponta: a cliente (192.168.10.101) mandou por SMTP pela mail e leu por IMAP com senha.

### Problema do INBOX no Dovecot 2.4 (item i do relatório), resolvido em duas etapas

- Sintoma: o login no IMAP funcionava e a listagem de pastas também, mas abrir a caixa dava `curl: (67) Select failed`. No log do Dovecot (`journalctl -u dovecot`): `Mailbox INBOX: Failed to autocreate mailbox: Permission denied`. O `ls` mostrou que a pasta `~/Maildir` do usuário existia e que o Postfix tinha entregue as mensagens em `Maildir/new`, então o problema era só do Dovecot.
- Causa (conferida com `doveconf -n | grep -E '^(mail_|namespace)'`): o padrão do Debian traz `mail_inbox_path = /var/mail/%{user}` (INBOX no formato mbox antigo). Eu troquei `mail_driver` e `mail_path` pro formato Maildir, mas esse caminho do INBOX ficou, então o Dovecot tentava criar o INBOX em `/var/mail/<usuário>`, pasta do sistema que o usuário não pode escrever.
- Primeira correção, errada: deixei `mail_inbox_path =` vazio, supondo que significava "usar a raiz do Maildir". O erro de permissão sumiu, mas o `doveadm mailbox status` dava `messages=0` mesmo com 3 arquivos em `new`, porque o Dovecot passou a criar um INBOX novo e vazio em `~/Maildir/.INBOX`. Apaguei essa pasta à mão (`rm -r /home/matheus/Maildir/.INBOX`).
- Como achei a causa certa: o `doveadm -o 'mail_inbox_path=~/Maildir' mailbox status -u matheus messages INBOX` (que muda a configuração só pra aquela consulta, sem alterar nada) mostrou `messages=3`.
- Correção certa: `mail_inbox_path = ~/Maildir` (apontar explicitamente pra raiz do Maildir) no `email/conf/99-cardeal.conf`. Depois disso: `INBOX messages=4` e a leitura pelo IMAP funcionou.
- Lição pro relatório: ao trocar o formato de caixa de um serviço, conferir também os parâmetros do padrão da distribuição que continuam valendo (aqui o do INBOX), e testar a leitura além da entrega. Valeu também ter usado o log e o `doveadm` pra achar a causa em vez de ficar chutando, e ter testado a correção sem alterar a configuração antes de aplicar.
- Como o script é idempotente (pacotes já instalados, contas puladas, só reaplica a configuração e reinicia), reaplicá-lo duas vezes na correção foi seguro.

## Etapa 15: captura do DHCP no Wireshark

### Como capturei

- O Wireshark não precisa ser instalado dentro das VMs: o VirtualBox grava o tráfego de uma placa de rede de uma VM direto em arquivo, até na rede interna. Gravei na placa da cliente (que participa da conversa), com `VBoxManage controlvm cliente nictracefile1 <arquivo>` e `VBoxManage controlvm cliente nictrace1 on`.
- Pra forçar o ciclo completo do DHCP, na cliente (como root) agendei a queda e a subida da placa: `systemd-run --on-active=3 --unit=renova-dhcp /bin/sh -c 'ifdown enp0s3; sleep 2; ifup enp0s3'`. Depois desliguei a gravação com `VBoxManage controlvm cliente nictrace1 off`.
- A sessão SSH não caiu, porque o servidor devolveu o mesmo IP (`192.168.10.101`) em 2 segundos e uma conexão TCP sobrevive a isso.
- O arquivo bruto tinha 1068 pacotes, porque pegou também o tráfego da minha sessão SSH. Filtrei só o DHCP com o `tshark` (`-Y 'bootp && frame.number >= 920' -w dhcp.pcapng -F pcapng`), ficando com 5 pacotes em `wireshark/dhcp.pcapng`. O VirtualBox grava em `.pcap`, e o `tshark` converteu pra `.pcapng`, que é o formato que o enunciado pede.

### Análise das mensagens (item 2a do enunciado)

Todas as mensagens têm o MAC da cliente `08:00:27:e1:00:dc` e o servidor DHCP é a gateway (`192.168.10.1`, MAC `08:00:27:34:dc:dc`). O cliente usa a porta UDP 68 e o servidor a 67.

| # | Mensagem | IP de origem | IP de destino | Observação |
|---|---|---|---|---|
| 1 | Release (tipo 7) | 192.168.10.101 | 192.168.10.1 | A cliente devolve o endereço quando a placa cai. Vai direto pro servidor (unicast), porque a cliente ainda tem IP. |
| 2 | Discover (tipo 1) | 0.0.0.0 | 255.255.255.255 | Broadcast: a cliente ainda não tem IP e procura um servidor DHCP. MAC de destino `ff:ff:ff:ff:ff:ff`. |
| 3 | Offer (tipo 2) | 192.168.10.1 | 192.168.10.101 | O servidor oferece o `192.168.10.101` (campo "Your IP"). |
| 4 | Request (tipo 3) | 0.0.0.0 | 255.255.255.255 | Broadcast: a cliente pede formalmente o endereço oferecido (e avisa os outros servidores que escolheu este). |
| 5 | Ack (tipo 5) | 192.168.10.1 | 192.168.10.101 | O servidor confirma a concessão e entrega as opções. |

- As mensagens 2 a 5 usam o mesmo identificador de transação (`0x85301bfa`), que liga as quatro como uma conversa só. O Release tem outro (`0x3ffc0f1b`), porque é uma conversa separada.
- O Discover e o Request vão de `0.0.0.0` pra `255.255.255.255` porque a cliente ainda não tem endereço (o Request também, pois ainda não confirmou). O Offer e o Ack já vão pro IP da cliente (unicast), mas só chegam nela pelo MAC dela.
- Opções que o servidor entregou no Ack: máscara `255.255.255.0`, roteador (gateway padrão) `192.168.10.1`, servidores DNS `192.168.10.10` e `1.1.1.1` (a ordem que configurei no `dhcpd.conf`), domínio `cardeal.local`, tempo de concessão de `600` segundos (10 minutos, o `default-lease-time` que escolhi), servidor DHCP `192.168.10.1` e broadcast `192.168.10.255`. Tudo bate com o `dhcp/conf/dhcpd.conf`.
- Protocolos usados na troca (camadas): Ethernet (enlace), IP e UDP (rede e transporte) e DHCP (aplicação). O DHCP usa UDP (não TCP) porque o cliente ainda não tem endereço pra abrir uma conexão.
- Lição pro relatório: o cliente é o `dhcpcd`, e a placa teve o ciclo completo (Release e depois Discover, Offer, Request, Ack). O 920 do arquivo bruto era um Release que o `ifdown` mandou.

- Print do Wireshark com a captura aberta e o filtro `dhcp` (5 pacotes: Release, Discover, Offer, Request e ACK, com o mesmo Transaction ID `0x85301bfa` nos quatro do ciclo): `relatorio/wireshark-dhcp.png`.

## Etapa 16: capturas do DNS, HTTP e e-mail no Wireshark

### Como capturei

- Mesmo método do DHCP: gravei a placa da cliente pelo VirtualBox (`nictracefile1` e `nictrace1 on`) enquanto rodei, na cliente, três ações em sequência: `dig www.cardeal.local`, `curl -s http://www.cardeal.local -o /dev/null -w '%{http_code}\n'` (resposta `200`) e o envio de e-mail por SMTP com `curl --url smtp://mail.cardeal.local --mail-from joao@cardeal.local --mail-rcpt matheus@cardeal.local --upload-file /tmp/msg.txt`.
- O arquivo bruto tinha 1006 pacotes (tem também o tráfego da minha sessão SSH). Separei com o `tshark` em três arquivos filtrados, em `wireshark/`: `dns.pcapng` (filtro `dns`, 10 pacotes), `http.pcapng` (filtro `tcp.port == 80 && ip.addr == 192.168.10.10`, 10 pacotes) e `email.pcapng` (filtro `tcp.port == 25`, 21 pacotes). Apaguei o arquivo bruto.
- De propósito, o e-mail capturado é só o envio por SMTP. A leitura por IMAP manda a senha em texto puro (desliguei o TLS pra poder analisar o protocolo), e uma captura dela deixaria a senha da conta dentro do arquivo versionado no git.

### DNS (item 2b do enunciado)

- Consulta: a cliente (`192.168.10.101`, porta UDP `56721`) perguntou ao `192.168.10.10` (porta `53`) o registro tipo A (`1`) do nome `www.cardeal.local`, com o identificador `0x0cec`.
- Resposta: veio do `192.168.10.10`, a VM infra (o BIND), com a flag de resposta e a flag `aa` (autoritativa, porque a infra é a dona da zona `cardeal.local`), e o registro `www.cardeal.local A 192.168.10.10`. A resposta saiu 0,16 milissegundo depois da consulta.
- Nome da consulta: `www.cardeal.local`. Servidor que respondeu: `192.168.10.10` (infra).
- O `curl` também consultou o DNS: perguntou o registro A (`1`) e o AAAA (IPv6, tipo `28`) de `www.cardeal.local` e de `mail.cardeal.local`, na mesma porta de origem, com identificadores diferentes. O A de `mail.cardeal.local` respondeu `192.168.10.20`. O AAAA veio vazio (autoritativo) porque a zona só tem registros IPv4.
- O DNS usa UDP, porta 53, e a cliente sabia a quem perguntar porque o DHCP entregou o `192.168.10.10` como servidor DNS (aparece no `resolv.conf` da cliente).
- Observação: o `dig` avisou `.local is reserved for Multicast DNS`. O domínio `.local` é reservado pro mDNS (RFC 6762), mas o enunciado manda usar `cardeal.local`. Num laboratório isolado funciona, e a consulta foi por DNS normal pro BIND, que respondeu. Em máquinas com mDNS/avahi ligados poderia haver conflito.

### HTTP (item 2c do enunciado)

- Handshake TCP (3 vias), a cliente `192.168.10.101:32854` pra infra `192.168.10.10:80`:
  1. SYN, da cliente (seq 1020401302).
  2. SYN, ACK, da infra (seq 3961651151, ack 1020401303).
  3. ACK, da cliente (ack 3961651152). Conexão estabelecida.
- Em seguida o GET (pacote 4, PSH e ACK): `GET / HTTP/1.1` com `Host: www.cardeal.local`. A URL da página que aparece na mensagem é `http://www.cardeal.local/` (o `Host` mais o caminho `/`).
- Resposta (pacote 6): `HTTP/1.1 200 OK` com o HTML da página.
- Encerramento: a cliente manda FIN, ACK (pacote 8), a infra responde FIN, ACK (pacote 9) e a cliente fecha com ACK (pacote 10). Quem fechou primeiro foi a cliente, depois de receber a página.
- Protocolos: Ethernet, IP, TCP (porta 80, orientado a conexão, por isso o handshake) e HTTP.

### E-mail por SMTP (item 2d do enunciado)

- Quem iniciou a comunicação: a cliente. Foi ela que abriu a conexão TCP, com um SYN de `192.168.10.101:60624` pra `192.168.10.20:25` (a mail). O servidor só respondeu (SYN, ACK) e falou depois que a conexão abriu.
- O primeiro dado do SMTP vem do servidor (o banner `220 mail.cardeal.local ESMTP Cardeal`), mas isso é só a saudação que o SMTP manda quando alguém se conecta. A iniciativa foi da cliente, que conduz o diálogo com comandos, e o servidor responde com códigos numéricos.
- Troca de mensagens SMTP, na ordem: `220` (saudação do servidor), `EHLO msg.txt` (a cliente se apresenta, o nome é só o do arquivo que o `curl` enviou), `250` com as capacidades do servidor, `MAIL FROM:<joao@cardeal.local>` (`250 2.1.0 Ok`), `RCPT TO:<matheus@cardeal.local>` (`250 2.1.5 Ok`), `DATA` (`354 End data with <CR><LF>.<CR><LF>`), as linhas da mensagem terminadas por um ponto sozinho (`250 2.0.0 Ok: queued as D7A7740086`) e `QUIT` (`221 2.0.0 Bye`). Depois a conexão se encerra com FIN e ACK.
- Detalhe de segurança, visível na captura: a lista de capacidades (`250-...`) não tem `STARTTLS` nem `AUTH`. Isso confirma que o servidor não oferece TLS (desliguei de propósito, no laboratório) nem autenticação no envio (o Postfix libera por origem, via `mynetworks`). Por isso o tráfego aparece inteiro em texto puro no Wireshark, inclusive o corpo da mensagem.
- O identificador `D7A7740086` é o código da fila do Postfix, o mesmo que dá pra procurar no log da mail.
- Protocolos: Ethernet, IP, TCP (porta 25) e SMTP.

- Prints do Wireshark com cada captura aberta: `relatorio/wireshark-dns.png` (consultas e respostas do DNS, com a infra respondendo `A 192.168.10.10`), `relatorio/wireshark-http.png` (handshake TCP, `GET / HTTP/1.1` e `HTTP/1.1 200 OK (text/html)`) e `relatorio/wireshark-email.png` (a conversa SMTP inteira, da conexão da cliente até o `221 Bye`, com a mensagem em texto puro).

## Topologia

- Diagrama em `topologia/topologia.png` (e o fonte editável `topologia/topologia.svg`, de onde gerei o PNG com o `rsvg-convert`). Mostra a Internet ligada à gateway pelo NAT do VirtualBox (`enp0s3`, `10.0.2.15`), a gateway com a LAN `enp0s8` em `192.168.10.1` (roteamento, NAT com nftables e DHCP), a rede interna `cardeal-lan` (`192.168.10.0/24`) e as três máquinas ligadas nela: infra (`192.168.10.10`, DNS, Web e Samba), mail (`192.168.10.20`, Postfix e Dovecot) e cliente (IP por DHCP na faixa `.100` a `.200`).
- Desenhei o SVG à mão (em vez de usar uma ferramenta de diagrama) pra controlar o layout, e conferi o PNG olhando a imagem antes de commitar.

## Relatório

- O relatório final está em `relatorio/relatorio.pdf` (16 páginas). Como o computador não tem `pandoc` nem LaTeX, escrevi em HTML e imprimi em PDF com o Chromium. O fonte HTML não fica no repositório: o que vai na entrega é só o relatório em si (o PDF). O HTML continua no histórico do git, na versão do commit `5df7785` (`git show 5df7785:relatorio/relatorio.html`). Os prints da pasta `relatorio/` continuam lá porque o relatório cita eles e servem de evidência.
- A estrutura segue o enunciado: descrição e topologia (3a), configuração das VMs (3b), endereçamento (3c), testes (3d), protocolos da camada de aplicação até a de rede (itens 1 e 3e), capturas (3f), análise (itens 2 e 3g), justificativas (3h), dificuldades (3i), scripts (item 4) e uma conclusão com as limitações.
- Conferi o PDF olhando as páginas (capa, tabelas e figuras) antes de commitar. Dois ajustes depois da conferência: encolhi um pouco as figuras do Wireshark pra não sobrar meia página em branco, e troquei a frase "cada um dos testes foi conferido no lado do servidor" por "vários deles", porque nem todos foram conferidos lá e a frase afirmava demais.
- Decisão sobre o DNS do DHCP: o `1.1.1.1` ficou como segundo servidor DNS de contingência (se a infra cair, a cliente continua resolvendo a internet), e não foi retirado. O relatório e as capturas já refletem isso (o Ack do DHCP traz `192.168.10.10` e `1.1.1.1`).
- Fechei também a pendência das ferramentas da cliente: `cliente/01-ferramentas.sh` instala `curl`, `bind9-dnsutils` (dig) e `smbclient`.
- O texto do relatório cita o POP3 como habilitado mas não testado, e que o SMB e o IMAP não foram capturados no Wireshark (o IMAP carregaria uma senha em texto puro). Deixei essas limitações explícitas na conclusão.

- Revisão final do PDF, lendo o texto inteiro e conferindo contra este diário. Achei e corrigi dois problemas: na tabela de testes (seção 5), a linha do e-mail juntava duas mensagens diferentes como se fosse uma (a de fila `D7A7740086`, da captura do Wireshark, e a lida pelo IMAP, de fila `DE7424007F`), e o texto misturava "o gateway" e "a gateway" quando falava da VM (padronizei "a gateway"). Regerei o PDF depois das correções e conferi a página alterada. O resto (endereços, MACs, versões, números de pacote, identificadores de transação e as respostas do item 2) bateu com o diário.

## Etapa 17: revisão final (2026-11-29)

Revisão do repositório feita pelo João, pra deixar a documentação e as configurações mais fáceis de conferir. Nada do que foi provado nas VMs mudou de comportamento.

### Ajustes nas configurações

- `email/conf/postfix-ajustes.conf`: `disable_vrfy_command = yes`. Sem isso, qualquer máquina da LAN descobre se uma conta existe com `VRFY` (o Postfix respondia `252 2.0.0 matheus@cardeal.local`). Conferido num Debian 13 de teste: `postfix check` sem erro, `VRFY` recusado, e envio e leitura continuam funcionando.
- `web/conf/cardeal.conf`: `Options -Indexes` e `AllowOverride None`. Uma pasta sem `index.html` agora responde `403` em vez de listar os arquivos (conferido criando uma pasta vazia no site), e nenhum `.htaccess` muda a configuração. `apache2ctl configtest` sem erro, e a página da empresa continua respondendo `200`.
- `dhcp/conf/dhcpd.conf`: o comentário ainda dizia que o `1.1.1.1` era provisório "enquanto o DNS da infra não existe". Atualizado pra decisão final (contingência). Só comentário, a configuração é a mesma.
- Pra aplicar nas VMs: rodar de novo `web/01-web.sh` na infra e `email/02-email.sh` na mail. Os dois scripts são seguros pra repetir (não pedem senha de novo se ela já existe).

### Fim de linha dos arquivos (item i)

- Num clone feito no Windows (`core.autocrlf=true`), os scripts e configurações vinham com CRLF, o que quebra tudo no Linux (o bash lê `set -euo pipefail\r`). Solução: `.gitattributes` forçando LF nos scripts e configurações, pra qualquer clone entregar os arquivos certos pras VMs.

### Documentação

- `PARECER.md`: o parecer prévio (que só existia em PDF) transcrito em Markdown, com um adendo de como ficou cada passo do plano e os dois desvios.
- `ENTREGA.md`: checklist que liga cada item do enunciado (1, 2a a 2d com as respostas, 3a a 3i, 4 e as dicas) ao arquivo do repositório onde ele está.
- `README.md`: autores, diagrama da topologia e links pra documentação.
- Este diário: sumário no topo e notas "(Resolvido: ...)" nas pendências que foram fechadas em etapas posteriores, sem mudar o que foi registrado na época.
