#!/usr/bin/env bash
# Cria as VMs do projeto Cardeal no VirtualBox.
#
# Uso:
#   ./criar-vms.sh gateway      cria só a VM gateway
#   ./criar-vms.sh infra        cria só a VM infra
#   ./criar-vms.sh mail         cria só a VM mail
#   ./criar-vms.sh cliente      cria só a VM cliente
#   ./criar-vms.sh todas        cria as quatro
#
# Pra só ver os comandos sem executar nada:
#   DRY_RUN=1 ./criar-vms.sh gateway
#
# Topologia de rede:
#   gateway: placa 1 NAT (WAN) + placa 2 rede interna cardeal-lan (LAN)
#   infra, mail: placa 1 rede interna cardeal-lan
#                + placa 2 NAT TEMPORARIA, só pra instalar pacotes.
#   Depois que o gateway estiver funcionando, remover a placa temporária com:
#     VBoxManage modifyvm <vm> --nic2 none
#   cliente: só a placa 1 na rede interna cardeal-lan, sem NAT. Instala
#            pela LAN, passando pelo gateway (DHCP, DNS e NAT de verdade).

set -euo pipefail

ISO="${ISO:-$HOME/VirtualBox ISOs/debian-13.7.0-amd64-netinst.iso}"
REDE_INTERNA="cardeal-lan"
DISCO_MB=8192
RAM_MB=512
CPUS=1

# executa COMANDO...
#   roda o comando recebido, ou só imprime ele quando DRY_RUN=1 (simulação)
executa() {
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        printf '+'
        printf ' %q' "$@"
        printf '\n'
    else
        "$@"
    fi
}

# cria_vm NOME TIPO
#   entrada:
#     NOME : nome da VM no VirtualBox (gateway, infra, mail ou cliente)
#     TIPO : "gateway" (placas NAT + rede interna), "servidor" (rede interna + NAT temporária)
#            ou "lan" (só a rede interna)
#   saída: VM registrada, com disco e ISO anexados (ou só os comandos, se DRY_RUN=1)
cria_vm() {
    local nome="$1"
    local placas="$2"

    # se a VM já existe não cria de novo
    if [[ "${DRY_RUN:-0}" != "1" ]] && VBoxManage showvminfo "$nome" >/dev/null 2>&1; then
        echo "VM '$nome' já existe, pulando."
        return 0
    fi

    echo "==> Criando VM '$nome'"

    # cria e registra a VM vazia no VirtualBox, marcada como Debian 64 bits
    executa VBoxManage createvm --name "$nome" --ostype Debian_64 --register

    # define memória, CPU, vídeo mínimo, sem áudio nem USB, e boot pelo DVD antes do disco
    executa VBoxManage modifyvm "$nome" \
        --memory "$RAM_MB" --cpus "$CPUS" \
        --graphicscontroller vmsvga --vram 16 \
        --audio-driver none --usb off \
        --boot1 dvd --boot2 disk --boot3 none --boot4 none

    if [[ "$placas" == "gateway" ]]; then
        # gateway: placa 1 em NAT (sai pra internet) e placa 2 na rede interna (LAN)
        executa VBoxManage modifyvm "$nome" \
            --nic1 nat \
            --nic2 intnet --intnet2 "$REDE_INTERNA"
    elif [[ "$placas" == "lan" ]]; then
        # lan: só a placa 1 na rede interna, a internet vem pelo gateway
        executa VBoxManage modifyvm "$nome" \
            --nic1 intnet --intnet1 "$REDE_INTERNA"
    else
        # servidor: placa 1 na rede interna (LAN) e placa 2 em NAT só pra instalar pacotes
        executa VBoxManage modifyvm "$nome" \
            --nic1 intnet --intnet1 "$REDE_INTERNA" \
            --nic2 nat
    fi

    # pasta onde o VirtualBox guarda as VMs (pra montar o caminho do disco)
    local pasta
    pasta="$(VBoxManage list systemproperties | sed -n 's/^Default machine folder: *//p')"
    local disco="$pasta/$nome/$nome.vdi"

    # cria o disco virtual VDI (dinâmico, cresce até o tamanho máximo)
    executa VBoxManage createmedium disk --filename "$disco" --size "$DISCO_MB" --format VDI

    # adiciona a controladora SATA na VM
    executa VBoxManage storagectl "$nome" --name SATA --add sata --controller IntelAhci

    # liga o disco virtual na porta 0 da controladora
    executa VBoxManage storageattach "$nome" --storagectl SATA --port 0 --device 0 \
        --type hdd --medium "$disco"

    # coloca a ISO do Debian no leitor de DVD, na porta 1
    executa VBoxManage storageattach "$nome" --storagectl SATA --port 1 --device 0 \
        --type dvddrive --medium "$ISO"

    # avisa se foi simulação ou se criou de verdade
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        echo "(simulação) nada foi criado."
    else
        echo "VM '$nome' criada."
    fi
}

# qual VM criar (primeiro argumento do script)
alvo="${1:-}"

# confere se a ISO existe antes de começar (na simulação não precisa)
if [[ "${DRY_RUN:-0}" != "1" && ! -f "$ISO" ]]; then
    echo "ISO não encontrada: $ISO" >&2
    exit 1
fi

case "$alvo" in
    gateway) cria_vm gateway gateway ;;
    infra)   cria_vm infra servidor ;;
    mail)    cria_vm mail servidor ;;
    cliente) cria_vm cliente lan ;;
    todas)
        cria_vm gateway gateway
        cria_vm infra servidor
        cria_vm mail servidor
        cria_vm cliente lan
        ;;
    *)
        echo "Uso: $0 {gateway|infra|mail|cliente|todas}" >&2
        exit 1
        ;;
esac
