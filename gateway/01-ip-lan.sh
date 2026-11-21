#!/usr/bin/env bash
# Configura o IP fixo da LAN (enp0s8) na VM gateway.
#
# Uso (dentro da VM, como root):
#   su -
#   ./01-ip-lan.sh

set -euo pipefail

# precisa ser root pra mexer na configuração de rede
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# copia a configuração da interface pro lugar que o ifupdown lê
install -m 644 "$DIR/conf/enp0s8" /etc/network/interfaces.d/enp0s8

# derruba a interface se já estiver configurada (ignora o erro se não estiver)
ifdown enp0s8 2>/dev/null || true

# sobe a interface com o IP novo
ifup enp0s8

# mostra o resultado
ip -br a show enp0s8
