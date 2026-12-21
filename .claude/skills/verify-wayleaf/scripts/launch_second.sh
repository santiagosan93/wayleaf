#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT"

second_port=$((VERIFY_PORT + 1))
second_pid_file="$VERIFY_DIR/server2.pid"
[ -f "$VERIFY_DIR/server.pid" ] || { echo "launch.sh must run first"; exit 1; }
if [ -n "$(lsof -iTCP:"$second_port" -sTCP:LISTEN -nP -t 2>/dev/null || true)" ]; then
  echo "port $second_port is taken"; exit 1
fi

export WAYLEAF_FAKE_GOOGLE=true
export WAYLEAF_FAKE_GOOGLE_UID="${WAYLEAF_FAKE_GOOGLE_UID:-fake-google-uid-second}"
export WAYLEAF_FAKE_GOOGLE_EMAIL="${WAYLEAF_FAKE_GOOGLE_EMAIL:-second@example.com}"
export WAYLEAF_FAKE_GOOGLE_NAME="${WAYLEAF_FAKE_GOOGLE_NAME:-Sam Lee}"
nohup bin/rails server -b 127.0.0.1 -p "$second_port" -P "$second_pid_file" >"$VERIFY_DIR/server2.log" 2>&1 &

for _ in $(seq 1 120); do
  [ "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$second_port/up")" = 200 ] && { echo "READY http://127.0.0.1:$second_port as $WAYLEAF_FAKE_GOOGLE_NAME pid=$(cat "$second_pid_file")"; exit 0; }
  sleep 0.5
done
echo "NOT READY. Tail of $VERIFY_DIR/server2.log:"; tail -30 "$VERIFY_DIR/server2.log"; exit 1
