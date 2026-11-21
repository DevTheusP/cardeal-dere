#!/usr/bin/env bash
# Instala e configura o servidor Web (Apache) na VM infra.
#
# Uso (dentro da infra, como root):
#   su -
#   bash /home/theus/web/01-web.sh

set -euo pipefail

# precisa ser root pra instalar pacote e mexer em /etc
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar conf/ e site/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# instala o Apache e o curl (usado nos testes)
apt-get install -y apache2 curl

# cria a pasta do site e copia a página da empresa
install -d -m 755 /var/www/cardeal
install -m 644 "$DIR/site/index.html" /var/www/cardeal/index.html

# copia a configuração do site
install -m 644 "$DIR/conf/cardeal.conf" /etc/apache2/sites-available/cardeal.conf

# desativa a página padrão e ativa a da Cardeal
a2dissite 000-default
a2ensite cardeal

# confere a sintaxe da configuração antes de recarregar
apache2ctl configtest

# liga o serviço pra subir no boot e reinicia com a configuração nova
systemctl enable apache2
systemctl restart apache2

# mostra o estado do serviço
systemctl --no-pager --lines=5 status apache2

# mostra que ele está escutando na porta 80 (TCP)
ss -tlnp | grep ':80 ' || true

# testes: cabeçalho da resposta e começo da página, pelo nome
echo "--- cabeçalho de http://www.cardeal.local"
curl -sI http://www.cardeal.local
echo "--- começo da página"
curl -s http://www.cardeal.local | head -8
