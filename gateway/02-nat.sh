#!/usr/bin/env bash
# Liga o roteamento e o NAT no gateway (LAN sai pra internet pela WAN).
#
# Uso (dentro da VM, como root):
#   su -
#   bash /home/theus/gateway/02-nat.sh

set -euo pipefail

# precisa ser root pra mexer em sysctl e firewall
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# guarda a configuração do encaminhamento de pacotes de forma permanente
install -m 644 "$DIR/conf/99-ip-forward.conf" /etc/sysctl.d/99-ip-forward.conf

# aplica agora, sem precisar reiniciar (mostra o valor aplicado)
sysctl -p /etc/sysctl.d/99-ip-forward.conf

# confere só a sintaxe das regras antes de instalar (-c não aplica nada)
nft -c -f "$DIR/conf/nftables.conf"

# copia as regras pro arquivo que o serviço nftables lê
install -m 644 "$DIR/conf/nftables.conf" /etc/nftables.conf

# liga o serviço pra subir no boot
systemctl enable nftables

# carrega as regras agora
systemctl restart nftables

# mostra as regras que ficaram ativas
nft list ruleset
