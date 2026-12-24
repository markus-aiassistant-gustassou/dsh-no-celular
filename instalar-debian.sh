#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

NODE_VERSION="v24.23.0"
NODE_DIR="/opt/node-$NODE_VERSION-linux-arm64"
NODE_SHA="2887a787e600588c0bac69748f8544b5627aff1e6957634225e6f59940297d7b"
DSH_VERSION="0.3.0-rc.4"

echo "== Pacotes básicos do Debian =="
apt-get update
apt-get install -y ca-certificates curl xz-utils

if [ -x "$NODE_DIR/bin/node" ]; then
  echo "Node.js $NODE_VERSION já está instalado."
else
  echo "== Baixando o Node.js $NODE_VERSION para Linux ARM64 =="
  curl -fsSL "https://nodejs.org/dist/$NODE_VERSION/node-$NODE_VERSION-linux-arm64.tar.xz" -o /tmp/node.tar.xz
  echo "$NODE_SHA  /tmp/node.tar.xz" | sha256sum -c -
  tar -xJf /tmp/node.tar.xz -C /opt
  rm -f /tmp/node.tar.xz
fi

ln -sfn "$NODE_DIR/bin/node" /usr/local/bin/node
ln -sfn "$NODE_DIR/bin/npm" /usr/local/bin/npm
ln -sfn "$NODE_DIR/bin/npx" /usr/local/bin/npx

if [ -x /usr/local/bin/dsh ] && [ "$(/usr/local/bin/dsh --version 2>/dev/null || true)" = "$DSH_VERSION" ]; then
  echo "DSH $DSH_VERSION já está instalado."
else
  echo "== Instalando o DSH $DSH_VERSION =="
  npm install -g "@deepseek-ai/dsh@$DSH_VERSION" --allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,protobufjs
  ln -sfn "$NODE_DIR/bin/dsh" /usr/local/bin/dsh
fi

echo "== Versões instaladas =="
node -v
npm -v
dsh --version
