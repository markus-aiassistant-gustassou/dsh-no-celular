#!/bin/bash
set -u
BASE=/data/data/com.termux/files/home
LOG="$BASE/dsh-web.log"
echo "$$" > "$BASE/dsh-proxy.pid"

dsh web --no-open --host 127.0.0.1 --port 3079 > "$LOG" 2>&1 &
DSH_PID=$!

for i in $(seq 1 120); do
  if grep -q 'token=' "$LOG" 2>/dev/null; then
    break
  fi
  if ! kill -0 "$DSH_PID" 2>/dev/null; then
    echo "DSH encerrou antes de mostrar o link" >&2
    wait "$DSH_PID" || true
    exit 1
  fi
  sleep 1
done

if ! grep -q 'token=' "$LOG" 2>/dev/null; then
  echo "DSH não mostrou o link em 120 segundos" >&2
  kill "$DSH_PID" 2>/dev/null || true
  exit 1
fi

exec node "$BASE/dsh-local-proxy.js"
