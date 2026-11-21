#!/usr/bin/env bash
# Fixa o IP da mail na LAN (192.168.10.20).
#
# Uso (dentro da mail, como root):
#   su -
#   bash /home/theus/email/01-ip-fixo.sh
#
# A conexão SSH cai quando o IP muda. Depois de uns 10 segundos, reconecte
# no endereço novo (192.168.10.20).

set -euo pipefail

# precisa ser root pra mexer na rede
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# a troca roda em segundo plano, 3 segundos depois, porque o SSH cai quando o IP muda
# e um ifup rodando dentro da sessão morreria junto com ela. A ordem importa:
#   1. ifdown com a configuração antiga ainda no lugar (solta o IP do DHCP direito)
#   2. instala a configuração nova de rede
#   3. ifup com o IP fixo
#   4. instala o resolv.conf (depois do ifup, senão o cliente DHCP apaga)
systemd-run --on-active=3 --unit=troca-ip-mail /bin/sh -c "
    ifdown enp0s3 || true
    install -m 644 '$DIR/conf/interfaces' /etc/network/interfaces
    ifup enp0s3
    install -m 644 '$DIR/conf/resolv.conf' /etc/resolv.conf
"

echo "O IP vai mudar pra 192.168.10.20 em 3 segundos e a conexão SSH vai cair."
echo "Reconecte depois de uns 10 segundos."
