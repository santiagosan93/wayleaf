#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT"
mkdir -p "$VERIFY_DIR"

pid="$(our_pid)"
if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
  echo "already running as pid $pid; run cleanup.sh first"; exit 1
fi
if [ -n "$(port_owner)" ]; then
  echo "port $VERIFY_PORT is taken; pick another with VERIFY_PORT=<n>"; exit 1
fi

export WAYLEAF_FAKE_GOOGLE="${WAYLEAF_FAKE_GOOGLE:-true}"
bin/rails db:prepare tailwindcss:build

nohup bin/rails server -b 127.0.0.1 -p "$VERIFY_PORT" -P "$VERIFY_DIR/server.pid" >"$VERIFY_DIR/server.log" 2>&1 &
echo $! >"$VERIFY_DIR/launcher.pid"

for _ in $(seq 1 120); do
  "$(dirname "$0")/doctor.sh" >/dev/null && { echo "READY $VERIFY_URL pid=$(our_pid) db=$VERIFY_DB"; exit 0; }
  kill -0 "$(our_pid)" 2>/dev/null || break
  sleep 0.5
done
"$(dirname "$0")/doctor.sh" || true
echo "NOT READY. Tail of $VERIFY_DIR/server.log:"; tail -30 "$VERIFY_DIR/server.log"; exit 1
