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
#   infra, mail, cliente: placa 1 rede interna cardeal-lan
#                         + placa 2 NAT TEMPORARIA, só pra instalar pacotes.
#   Depois que o gateway estiver funcionando, remover a placa temporária com:
#     VBoxManage modifyvm <vm> --nic2 none

set -euo pipefail

ISO="${ISO:-$HOME/VirtualBox ISOs/debian-13.7.0-amd64-netinst.iso}"
REDE_INTERNA="cardeal-lan"
DISCO_MB=8192
RAM_MB=512
CPUS=1

executa() {
    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        printf '+'
        printf ' %q' "$@"
        printf '\n'
    else
        "$@"
    fi
}

cria_vm() {
    local nome="$1"
    local placas="$2"   # "gateway" ou "servidor"

    if [[ "${DRY_RUN:-0}" != "1" ]] && VBoxManage showvminfo "$nome" >/dev/null 2>&1; then
        echo "VM '$nome' já existe, pulando."
        return 0
    fi

    echo "==> Criando VM '$nome'"
    executa VBoxManage createvm --name "$nome" --ostype Debian_64 --register

    executa VBoxManage modifyvm "$nome" \
        --memory "$RAM_MB" --cpus "$CPUS" \
        --graphicscontroller vmsvga --vram 16 \
        --audio-driver none --usb off \
        --boot1 dvd --boot2 disk --boot3 none --boot4 none

    if [[ "$placas" == "gateway" ]]; then
        executa VBoxManage modifyvm "$nome" \
            --nic1 nat \
            --nic2 intnet --intnet2 "$REDE_INTERNA"
    else
        executa VBoxManage modifyvm "$nome" \
            --nic1 intnet --intnet1 "$REDE_INTERNA" \
            --nic2 nat
    fi

    # Disco virtual e leitor com a ISO de instalação
    local pasta
    pasta="$(VBoxManage list systemproperties | sed -n 's/^Default machine folder: *//p')"
    local disco="$pasta/$nome/$nome.vdi"

    executa VBoxManage createmedium disk --filename "$disco" --size "$DISCO_MB" --format VDI
    executa VBoxManage storagectl "$nome" --name SATA --add sata --controller IntelAhci
    executa VBoxManage storageattach "$nome" --storagectl SATA --port 0 --device 0 \
        --type hdd --medium "$disco"
    executa VBoxManage storageattach "$nome" --storagectl SATA --port 1 --device 0 \
        --type dvddrive --medium "$ISO"

    if [[ "${DRY_RUN:-0}" == "1" ]]; then
        echo "(simulação) nada foi criado."
    else
        echo "VM '$nome' criada."
    fi
}

alvo="${1:-}"

if [[ "${DRY_RUN:-0}" != "1" && ! -f "$ISO" ]]; then
    echo "ISO não encontrada: $ISO" >&2
    exit 1
fi

case "$alvo" in
    gateway) cria_vm gateway gateway ;;
    infra)   cria_vm infra servidor ;;
    mail)    cria_vm mail servidor ;;
    cliente) cria_vm cliente servidor ;;
    todas)
        cria_vm gateway gateway
        cria_vm infra servidor
        cria_vm mail servidor
        cria_vm cliente servidor
        ;;
    *)
        echo "Uso: $0 {gateway|infra|mail|cliente|todas}" >&2
        exit 1
        ;;
esac
