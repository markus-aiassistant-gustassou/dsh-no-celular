#!/data/data/com.termux/files/usr/bin/bash
# Helper de sincronização do perfil do DSH no celular.
# Uso: dsh-sincronizar [aplicar <arquivo> | enviar | status]
set -u

BASE_URL_RAW="https://raw.githubusercontent.com/markus-aiassistant-gustassou/dsh-no-celular/main"
SYNC_CFG_DIR="$HOME/.dsh-sync"
SYNC_CFG="$SYNC_CFG_DIR/bridge.env"
INCOMING="$HOME/dsh-perfil-incoming.tar.gz"
OUTGOING="$HOME/dsh-perfil-celular-para-pc.tar.gz"

load_bridge() {
  PC_URL=""; PC_BASIC_USER=""; PC_BASIC_PASS=""; PC_SYNC_TOKEN=""
  if [ -f "$SYNC_CFG" ]; then
    # shellcheck disable=SC1090
    . "$SYNC_CFG"
  fi
  PC_URL="${PC_URL%/}"
}

curl_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

make_curl_cfg() {
  local out
  mkdir -p "$SYNC_CFG_DIR"
  out="$SYNC_CFG_DIR/curlrc.$$"
  (
    umask 077
    {
      printf 'user = "%s"\n' "$(curl_escape "$PC_BASIC_USER:$PC_BASIC_PASS")"
      printf 'header = "X-Perfil-Sync-Token: %s"\n' "$(curl_escape "$PC_SYNC_TOKEN")"
      printf 'header = "Cache-Control: no-store"\n'
    } > "$out"
  )
  chmod 600 "$out" 2>/dev/null || true
  printf '%s' "$out"
}

find_download_archive() {
  local dir="$HOME/storage/downloads/DSH"
  [ -d "$dir" ] || return 0
  find -L "$dir" -maxdepth 1 -type f \( -name 'dsh-perfil-pc-para-celular*.tar.gz' -o -name 'dsh-perfil-pc-para-xiaomi*.tar.gz' \) -printf '%T@ %p\n' 2>/dev/null \
    | sort -nr | head -1 | cut -d' ' -f2-
}

bridge_download() {
  load_bridge
  [ -n "${PC_URL:-}" ] || return 1
  [ -n "${PC_SYNC_TOKEN:-}" ] || return 1
  local cfg hdr out expected actual
  cfg="$(make_curl_cfg)"
  hdr="$SYNC_CFG_DIR/headers.$$"
  out="$INCOMING"
  if curl -fsS --connect-timeout 10 --max-time 300 --config "$cfg" -D "$hdr" "$PC_URL/api/perfil-sync/export/latest" -o "$out"; then
    expected="$(awk 'tolower($1)=="x-perfil-sync-sha256:"{print $2}' "$hdr" 2>/dev/null | tr -d '\r' | tail -1)"
    actual="$(sha256sum "$out" 2>/dev/null | awk '{print $1}')"
    rm -f "$cfg" "$hdr"
    if [ -n "$expected" ] && [ "$expected" != "$actual" ]; then
      echo "O hash do pacote baixado pela ponte não confere." >&2
      rm -f "$out"
      return 1
    fi
    return 0
  fi
  rm -f "$cfg" "$hdr" "$out" 2>/dev/null || true
  return 1
}

apply_archive() {
  local src="$1"
  if [ ! -f "$src" ]; then
    echo "Arquivo não encontrado: $src" >&2
    return 1
  fi
  if [ "$src" != "$INCOMING" ]; then
    if ! cp "$src" "$INCOMING"; then
      echo "Não consegui copiar o pacote para $INCOMING" >&2
      return 1
    fi
  fi
  termux-wake-lock
  if [ -x "$HOME/bin/dsh-celular" ]; then
    "$HOME/bin/dsh-celular" parar || true
  fi
  echo "== Aplicando o perfil do PC =="
  if proot-distro login debian -- bash -lc '
set -euo pipefail
ARCHIVE=/data/data/com.termux/files/home/dsh-perfil-incoming.tar.gz
if tar -tzf "$ARCHIVE" | grep -Eq "(^|/)\.\.(/|$)|^/"; then
  echo "arquivo com caminho inseguro" >&2
  exit 1
fi
WORK=$(mktemp -d /tmp/dsh-sync-incoming.XXXXXX)
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT
tar -xzf "$ARCHIVE" -C "$WORK" --no-same-owner
if [ ! -f "$WORK/root/.dsh-sync/tool/sync-engine.mjs" ]; then
  echo "pacote sem motor de sincronização" >&2
  exit 1
fi
node "$WORK/root/.dsh-sync/tool/sync-engine.mjs" apply-phone --archive-root "$WORK/root" --config "$WORK/root/.dsh-sync/sync-config.json" | grep -v '^{'
'; then
    rm -f "$INCOMING"
    if [ -d "$HOME/storage/downloads/DSH" ]; then
      find -L "$HOME/storage/downloads/DSH" -maxdepth 1 -type f \
        \( -name 'dsh-perfil-pc-para-celular*.tar.gz' -o -name 'dsh-perfil-pc-para-xiaomi*.tar.gz' \) \
        -delete 2>/dev/null || true
      echo "Pacotes baixados removidos do Downloads."
    fi
    echo "== DSH atualizado; reiniciando =="
    if [ -x "$HOME/bin/dsh-celular" ]; then "$HOME/bin/dsh-celular"; fi
    return 0
  fi
  echo "Falhou ao aplicar. O DSH ficou parado e o backup está em /root/backups dentro do Debian." >&2
  return 1
}

send_phone() {
  termux-wake-lock
  if [ -x "$HOME/bin/dsh-celular" ]; then
    "$HOME/bin/dsh-celular" parar || true
  fi
  echo "== Gerando o pacote do celular =="
  if ! proot-distro login debian -- bash -lc 'set -o pipefail; node /root/.dsh-sync/sync-engine.mjs export-phone --out /data/data/com.termux/files/home/dsh-perfil-celular-para-pc.tar.gz | grep -v "^{"'; then
    echo "Falhou ao gerar o pacote do celular; o DSH não foi alterado." >&2
    if [ -x "$HOME/bin/dsh-celular" ]; then "$HOME/bin/dsh-celular"; fi
    return 1
  fi
  if [ ! -f "$OUTGOING" ]; then
    echo "O pacote não foi criado em $OUTGOING" >&2
    if [ -x "$HOME/bin/dsh-celular" ]; then "$HOME/bin/dsh-celular"; fi
    return 1
  fi
  # Reinicia o DSH local depois que o estado foi lido.
  if [ -x "$HOME/bin/dsh-celular" ]; then "$HOME/bin/dsh-celular"; fi
  load_bridge
  if [ -n "${PC_URL:-}" ] && [ -n "${PC_SYNC_TOKEN:-}" ]; then
    local cfg cfgfile sha
    cfg="$(make_curl_cfg)"
    sha="$(sha256sum "$OUTGOING" 2>/dev/null | awk '{print $1}')"
    if curl -fsS --connect-timeout 10 --max-time 300 --config "$cfg" \
      -H 'Content-Type: application/gzip' \
      -H "X-Perfil-Sync-Sha256: $sha" \
      --data-binary "@$OUTGOING" \
      "$PC_URL/api/perfil-sync/inbox"; then
      echo
      rm -f "$cfg" "$OUTGOING"
      echo "Pacote enviado ao PC."
      return 0
    fi
    rm -f "$cfg"
    echo "A ponte do PC não respondeu; vou guardar o pacote para envio manual." >&2
  fi
  mkdir -p "$HOME/storage/downloads/DSH" 2>/dev/null || true
  if cp "$OUTGOING" "$HOME/storage/downloads/DSH/dsh-perfil-celular-para-pc.tar.gz" 2>/dev/null; then
    rm -f "$OUTGOING"
    echo "Pacote salvo em ~/storage/downloads/DSH/dsh-perfil-celular-para-pc.tar.gz"
  else
    echo "Pacote guardado em $OUTGOING"
  fi
}

show_status() {
  if proot-distro login debian -- test -f /root/.dsh-sync/sync-engine.mjs 2>/dev/null; then
    proot-distro login debian -- node /root/.dsh-sync/sync-engine.mjs status
  else
    echo "O motor de sincronização ainda não está instalado no Debian."
    echo "Aplique primeiro um pacote dsh-perfil-pc-para-celular.tar.gz."
  fi
  if [ -f "$SYNC_CFG" ]; then
    load_bridge
    echo "Ponte configurada: ${PC_URL:-não}"
  else
    echo "Ponte ainda não configurada (sem $SYNC_CFG)."
  fi
}

COMMAND="${1:-}"
shift || true
case "$COMMAND" in
  "")
    ARCHIVE=""
    if [ -f "$SYNC_CFG" ]; then
      if bridge_download; then
        ARCHIVE="$INCOMING"
      fi
    fi
    if [ -z "${ARCHIVE:-}" ]; then
      ARCHIVE="$(find_download_archive)"
    fi
    if [ -z "${ARCHIVE:-}" ] || [ ! -f "$ARCHIVE" ]; then
      echo "Não encontrei pacote em ~/storage/downloads/DSH nem na ponte do PC." >&2
      echo "Baixe o arquivo no chat ou rode: dsh-sincronizar aplicar <arquivo>" >&2
      exit 1
    fi
    apply_archive "$ARCHIVE"
    ;;
  aplicar)
    ARCHIVE="${1:-}"
    if [ -z "${ARCHIVE:-}" ]; then
      ARCHIVE="$(find_download_archive)"
      [ -z "${ARCHIVE:-}" ] && { echo "uso: dsh-sincronizar aplicar <arquivo.tar.gz>" >&2; exit 1; }
    fi
    apply_archive "$ARCHIVE"
    ;;
  enviar)
    send_phone
    ;;
  status)
    show_status
    ;;
  *)
    echo "uso: dsh-sincronizar [aplicar <arquivo> | enviar | status]" >&2
    exit 2
    ;;
esac
