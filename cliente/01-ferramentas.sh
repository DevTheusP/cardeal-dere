#!/usr/bin/env bash
# Instala na VM cliente as ferramentas usadas nos testes dos serviços.
#   curl           testa o Web (HTTP) e o e-mail (SMTP e IMAP)
#   bind9-dnsutils fornece o dig, pra testar o DNS
#   smbclient      acessa as pastas compartilhadas (SMB, Samba)
#
# Uso (dentro da cliente, como root):
#   su -
#   bash /home/theus/cliente/01-ferramentas.sh

set -euo pipefail

# precisa ser root pra instalar pacote
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# instala as ferramentas (se já estiverem instaladas, o apt só avisa)
apt-get install -y curl bind9-dnsutils smbclient

# mostra as versões instaladas
curl --version | head -1
dig -v
smbclient --version
