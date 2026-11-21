#!/usr/bin/env bash
# Instala e configura o servidor DNS (BIND) na VM infra.
#
# Uso (dentro da infra, como root):
#   su -
#   bash /home/theus/dns/01-dns.sh

set -euo pipefail

# precisa ser root pra instalar pacote e mexer em /etc
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# instala o BIND e as ferramentas de consulta (dig)
apt-get install -y bind9 bind9-dnsutils

# copia as opções gerais e a lista de zonas
install -m 644 -o root -g bind "$DIR/conf/named.conf.options" /etc/bind/named.conf.options
install -m 644 -o root -g bind "$DIR/conf/named.conf.local" /etc/bind/named.conf.local

# copia os arquivos das zonas (direta e reversa)
install -m 644 -o root -g bind "$DIR/conf/db.cardeal.local" /etc/bind/db.cardeal.local
install -m 644 -o root -g bind "$DIR/conf/db.192.168.10" /etc/bind/db.192.168.10

# confere a sintaxe da configuração e das duas zonas antes de reiniciar
named-checkconf
named-checkzone cardeal.local /etc/bind/db.cardeal.local
named-checkzone 10.168.192.in-addr.arpa /etc/bind/db.192.168.10

# liga o serviço pra subir no boot e reinicia com a configuração nova
systemctl enable named
systemctl restart named

# espera o serviço ficar pronto
sleep 2

# testa se o BIND responde o nome certo antes de mexer no resolv.conf
resposta="$(dig +short +time=2 +tries=1 www.cardeal.local @127.0.0.1)"
if [[ "$resposta" != "192.168.10.10" ]]; then
    echo "o BIND não respondeu 192.168.10.10 pra www.cardeal.local (veio: '$resposta')" >&2
    echo "resolv.conf não foi alterado" >&2
    exit 1
fi

# o BIND respondeu, então a infra passa a usar ele mesmo como DNS
install -m 644 "$DIR/conf/resolv.conf" /etc/resolv.conf

# mostra o estado do serviço
systemctl --no-pager --lines=5 status named

# testes finais: nome direto, e-mail (MX), reverso e um nome da internet
echo "--- www.cardeal.local"
dig +short www.cardeal.local
echo "--- mail.cardeal.local"
dig +short mail.cardeal.local
echo "--- MX de cardeal.local"
dig +short MX cardeal.local
echo "--- reverso de 192.168.10.20"
dig +short -x 192.168.10.20
echo "--- deb.debian.org (via forwarder)"
dig +short deb.debian.org
