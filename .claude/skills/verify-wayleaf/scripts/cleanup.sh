#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
second_pid="$(cat "$VERIFY_DIR/server2.pid" 2>/dev/null || true)"
if [ -n "$second_pid" ] && kill -0 "$second_pid" 2>/dev/null; then
  kill "$second_pid"; echo "stopped second server pid $second_pid"
fi
pid="$(our_pid)"
if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
  kill "$pid"; for _ in $(seq 1 10); do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
  kill -0 "$pid" 2>/dev/null && kill -9 "$pid"
  echo "stopped pid $pid"
fi
if [ "${KEEP_DB:-0}" != 1 ]; then
  dropdb --if-exists "$VERIFY_DB" && echo "dropped database $VERIFY_DB"
fi
rm -rf "$VERIFY_DIR"
echo "evidence kept at $VERIFY_EVIDENCE"
