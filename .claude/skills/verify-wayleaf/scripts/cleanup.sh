#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
stop() {
  local pid running=()
  for pid in "$@"; do alive "$pid" && kill "$pid" && running+=("$pid"); done
  for pid in ${running[@]+"${running[@]}"}; do
    for _ in $(seq 1 20); do alive "$pid" || break; sleep 0.5; done
    alive "$pid" && kill -9 "$pid"
    echo "stopped pid $pid"
  done
}
stop "$(cat "$VERIFY_DIR/server2.pid" 2>/dev/null || true)" "$(our_pid)" "$(jobs_pid)"
if [ "${KEEP_DB:-0}" != 1 ]; then
  drop_databases
fi
rm -rf "$VERIFY_DIR"
echo "evidence kept at $VERIFY_EVIDENCE"
