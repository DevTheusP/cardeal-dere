#!/usr/bin/env bash
# Instala e configura o servidor DHCP (isc-dhcp-server) na LAN do gateway.
#
# Uso (dentro da VM, como root):
#   su -
#   bash /home/theus/gateway/03-dhcp.sh

set -euo pipefail

# precisa ser root pra instalar pacote e mexer em /etc
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# o pacote tenta subir o serviço ao instalar, mas ainda não tem configuração
# e a instalação falharia, então bloqueio o start durante a instalação
printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d
chmod +x /usr/sbin/policy-rc.d

# tira o bloqueio ao terminar, mesmo se der erro no meio
trap 'rm -f /usr/sbin/policy-rc.d' EXIT

# instala o servidor DHCP
apt-get install -y isc-dhcp-server

# copia a configuração do servidor (faixa, gateway, DNS, domínio)
install -m 644 "$DIR/conf/dhcpd.conf" /etc/dhcp/dhcpd.conf

# copia a escolha da interface onde ele escuta (só a LAN)
install -m 644 "$DIR/conf/isc-dhcp-server" /etc/default/isc-dhcp-server

# confere só a sintaxe da configuração antes de subir (-t não inicia nada)
dhcpd -t -cf /etc/dhcp/dhcpd.conf

# tira o bloqueio antes de ligar o serviço de verdade
rm -f /usr/sbin/policy-rc.d

# liga o serviço pra subir no boot e inicia agora
systemctl enable isc-dhcp-server
systemctl restart isc-dhcp-server

# mostra o estado do serviço
systemctl --no-pager --lines=5 status isc-dhcp-server

# mostra que ele está escutando na porta 67 (UDP)
ss -ulpn | grep ':67 ' || true
