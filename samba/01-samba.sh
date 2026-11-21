#!/usr/bin/env bash
# Instala e configura o servidor de arquivos (Samba, protocolo SMB) na VM infra.
# Cria o grupo cardeal, os usuários joao e matheus e a pasta compartilhada "empresa".
# Este script PEDE a senha de cada usuário no terminal (as senhas não ficam no repositório).
#
# Uso (dentro da infra, como root, num terminal interativo):
#   su -
#   bash /home/theus/samba/01-samba.sh

set -euo pipefail

# usuários que acessam a pasta compartilhada
USUARIOS=(joao matheus)

# precisa ser root pra instalar pacote, criar usuário e mexer em /etc
if [[ $EUID -ne 0 ]]; then
    echo "rode como root (su -)" >&2
    exit 1
fi

# pasta onde o script está (pra achar o conf/)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# instala o Samba
apt-get install -y samba

# cria o grupo dos funcionários (se ainda não existir)
getent group cardeal >/dev/null || groupadd cardeal

# cria cada usuário sem pasta pessoal e sem login no sistema (só serve pro Samba)
for u in "${USUARIOS[@]}"; do
    id "$u" >/dev/null 2>&1 || useradd -M -s /usr/sbin/nologin -G cardeal "$u"
    # garante que o usuário está no grupo, mesmo se já existia
    usermod -aG cardeal "$u"
done

# cria a pasta compartilhada: dono root, grupo cardeal, setgid (2770)
install -d -m 2770 -o root -g cardeal /srv/samba/empresa

# arquivo de exemplo pra aparecer na listagem durante os testes
if [[ ! -e /srv/samba/empresa/LEIA-ME.txt ]]; then
    echo "Pasta compartilhada da Cardeal Ltda (acesso via SMB)." > /srv/samba/empresa/LEIA-ME.txt
    chown root:cardeal /srv/samba/empresa/LEIA-ME.txt
    chmod 660 /srv/samba/empresa/LEIA-ME.txt
fi

# copia a configuração do Samba
install -m 644 "$DIR/conf/smb.conf" /etc/samba/smb.conf

# confere a sintaxe da configuração (-s mostra só o resultado, sem esperar Enter)
testparm -s >/dev/null

# cadastra cada usuário no Samba (pede a senha no terminal, duas vezes)
for u in "${USUARIOS[@]}"; do
    if pdbedit -L -u "$u" >/dev/null 2>&1; then
        echo "usuário $u já está no Samba, pulando."
    else
        echo "defina a senha do usuário $u no Samba:"
        smbpasswd -a "$u"
    fi
done

# o nmbd (NetBIOS) e o winbind (domínio) vêm junto no pacote mas o projeto não usa,
# então desliga os dois (ignora erro se não existirem)
systemctl disable --now nmbd winbind 2>/dev/null || true

# liga o serviço SMB pra subir no boot e reinicia com a configuração nova
systemctl enable smbd
systemctl restart smbd

# mostra o estado do serviço
systemctl --no-pager --lines=5 status smbd

# mostra que ele escuta só na porta 445 (TCP)
ss -tlnp | grep -E ':(139|445) ' || true

# mostra os usuários cadastrados e as permissões da pasta
echo "--- usuários do Samba"
pdbedit -L
echo "--- pasta compartilhada"
ls -ld /srv/samba/empresa
ls -l /srv/samba/empresa
