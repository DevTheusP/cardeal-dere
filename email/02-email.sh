#!/usr/bin/env bash
# Instala e configura o e-mail na VM mail: Postfix (SMTP) e Dovecot (IMAP e POP3).
# Cria as contas joao@cardeal.local e matheus@cardeal.local.
# Este script PEDE a senha de cada usuário no terminal (as senhas não ficam no repositório).
#
# Uso (dentro da mail, como root, num terminal interativo):
#   su -
#   bash /home/theus/email/02-email.sh

set -euo pipefail

# contas de e-mail (viram usuários do sistema, com a caixa em ~/Maildir)
USUARIOS=(joao matheus)

# precisa ser root pra instalar pacote, criar usuário e mexer em /etc
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# responde de antemão as perguntas da instalação do Postfix (sem tela interativa)
echo "postfix postfix/main_mailer_type select Internet Site" | debconf-set-selections
echo "postfix postfix/mailname string cardeal.local" | debconf-set-selections

# instala o Postfix (envio) e o Dovecot (leitura por IMAP e POP3)
DEBIAN_FRONTEND=noninteractive apt-get install -y postfix dovecot-core dovecot-imapd dovecot-pop3d

# cria cada conta com pasta pessoal e sem login no sistema (só serve pro e-mail)
for u in "${USUARIOS[@]}"; do
    id "$u" >/dev/null 2>&1 || useradd -m -s /usr/sbin/nologin "$u"
    # se ainda não tem senha, pede no terminal (duas vezes)
    if [[ "$(passwd -S "$u" | awk '{print $2}')" != "P" ]]; then
        echo "defina a senha da conta $u:"
        passwd "$u"
    fi
done

# aplica os ajustes do Postfix, um por linha (pula linhas vazias e comentários)
while IFS= read -r linha; do
    [[ -z "$linha" || "$linha" == \#* ]] && continue
    postconf -e "$linha"
done < "$DIR/conf/postfix-ajustes.conf"

# copia a configuração do Dovecot
install -m 644 "$DIR/conf/99-cardeal.conf" /etc/dovecot/conf.d/99-cardeal.conf

# confere a sintaxe do Postfix e do Dovecot antes de reiniciar
postfix check
doveconf -n >/dev/null

# liga os dois serviços pra subir no boot e reinicia com a configuração nova
systemctl enable postfix dovecot
systemctl restart postfix dovecot

# espera os serviços ficarem prontos
sleep 3

# mostra o estado dos serviços
systemctl --no-pager --lines=3 status postfix dovecot

# mostra as portas: 25 (SMTP), 110 (POP3) e 143 (IMAP)
ss -tlnp | grep -E ':(25|110|143) ' || true

# teste local: manda uma mensagem pro matheus e confere se chegou na caixa dele
printf 'Subject: teste local\n\nMensagem de teste do script.\n' | sendmail -f joao@cardeal.local matheus@cardeal.local
sleep 3
echo "--- caixa do matheus"
ls /home/matheus/Maildir/new
