#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

BASE_URL="https://raw.githubusercontent.com/markus-aiassistant-gustassou/dsh-no-celular/main"
WORK="$HOME/dsh-no-celular"

echo "== 1/4: preparando o Termux =="
pkg update
pkg install -y proot-distro curl

echo "== 2/4: baixando os arquivos do DSH para o celular =="
mkdir -p "$WORK" "$HOME/bin"
for item in dsh-celular dsh-celular-run.sh dsh-local-proxy.js instalar-debian.sh sincronizar-perfil.sh; do
  curl -fsSL "$BASE_URL/$item" -o "$WORK/$item"
done
cp "$WORK/dsh-celular" "$HOME/bin/dsh-celular"
cp "$WORK/sincronizar-perfil.sh" "$HOME/bin/dsh-sincronizar"
cp "$WORK/dsh-celular-run.sh" "$HOME/dsh-celular-run.sh"
cp "$WORK/dsh-local-proxy.js" "$HOME/dsh-local-proxy.js"
cp "$WORK/instalar-debian.sh" "$HOME/instalar-debian.sh"
chmod +x "$HOME/bin/dsh-celular" "$HOME/bin/dsh-sincronizar" "$HOME/dsh-celular-run.sh"
ln -sfn "$HOME/bin/dsh-sincronizar" "$PREFIX/bin/dsh-sincronizar"

echo "== 3/4: instalando o Debian dentro do Termux =="
if [ -d "$PREFIX/var/lib/proot-distro/containers/debian/rootfs" ]; then
  echo "Debian já está instalado."
else
  proot-distro install debian
fi

echo "== 4/4: instalando Node.js 24 e DSH 0.3.0-rc.4 dentro do Debian =="
proot-distro login debian -- bash /data/data/com.termux/files/home/instalar-debian.sh

echo "== Pronto =="
echo "Para abrir o DSH, digite: ~/bin/dsh-celular"
echo "Para parar o servidor, digite: ~/bin/dsh-celular parar"
