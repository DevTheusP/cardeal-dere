# Diário do projeto

Registro de cada passo: o que foi feito, comandos, saídas relevantes e problemas encontrados. Alimenta os itens h (justificativas) e i (dificuldades) do relatório.

## 2026-11-21: início

- Enunciado lido (Projeto de uma Infraestrutura de uma Empresa, Redes de Computadores).
- Repositório criado em `~/codes/cardeal-dere`, branch `main`.
- Estrutura de pastas criada conforme a dica D do enunciado (com `samba/` separada e `gateway/` com a grafia corrigida).
- Pendente: escolher a distro e definir o endereçamento.

## Etapa 1: instalação do VirtualBox

- Máquina host: Arch Linux (Omarchy), kernel `linux-omarchy` 7.2.15-1, com `linux-omarchy-headers` instalado.
- Tentativa 1: `sudo pacman -S virtualbox virtualbox-host-modules-arch`. Erro: `alvo não encontrado: virtualbox-host-modules-arch`.
- Causa: esse pacote de módulos só serve ao kernel `linux` padrão e não está disponível para o `linux-omarchy`.
- Solução: usar o módulo via DKMS, que compila para o kernel em uso: `sudo pacman -S virtualbox virtualbox-host-dkms virtualbox-guest-iso`.
- Verificação: `sudo modprobe vboxdrv && VBoxManage --version` retornou `7.2.22r175245`. Módulo carregado, VirtualBox funcionando.
- Usuário adicionado ao grupo `vboxusers` com `sudo usermod -aG vboxusers $USER` (vale após novo login).
- Dificuldade para o relatório (item i): nome de pacote de módulo do VirtualBox depende do kernel; com kernel customizado, usar DKMS.
