#!/data/data/com.termux/files/usr/bin/bash
set -u
ARCHIVE="${1:-}"
if [ -z "$ARCHIVE" ] || [ ! -f "$ARCHIVE" ]; then
  echo "uso: bash aplicar-perfil.sh /caminho/do/arquivo.tar.gz"
  exit 1
fi

DEST="$HOME/dsh-perfil-portatil.tar.gz"
if [ "$ARCHIVE" != "$DEST" ]; then
  if ! cp "$ARCHIVE" "$DEST"; then
    echo "não consegui copiar o arquivo para $DEST"
    exit 1
  fi
fi

termux-wake-lock

if [ -x "$HOME/bin/dsh-celular" ]; then
  "$HOME/bin/dsh-celular" parar || true
fi

echo "== Fazendo backup do perfil atual do celular =="
if ! proot-distro login debian -- bash -lc '
set -euo pipefail
mkdir -p /root/backups
stamp=$(date +%Y%m%d-%H%M%S)
backup="/root/backups/antes-do-perfil-pc-$stamp.tar.gz"
tar -czf "$backup" -C /root --exclude=backups .
echo "backup: $backup"
'; then
  echo "falhou o backup do perfil atual; nada foi alterado"
  exit 1
fi

echo "== Aplicando o perfil do PC =="
if ! proot-distro login debian -- bash -lc 'tar -xzf /data/data/com.termux/files/home/dsh-perfil-portatil.tar.gz -C / && bash /root/aplicar-perfil.sh'; then
  echo "falhou a aplicação do perfil; o backup está em /root/backups dentro do Debian"
  exit 1
fi

rm -f "$DEST"
echo "== Pronto =="
echo "Para abrir o DSH, rode: ~/bin/dsh-celular"
