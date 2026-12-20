#!/usr/bin/env bash
# Tear down only what launch.sh started: our server pid and our scratch database. Evidence is kept.
source "$(dirname "$0")/env.sh"
for f in server.pid launcher.pid; do
  pid="$(cat "$VERIFY_DIR/$f" 2>/dev/null)"
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    kill "$pid"; for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
    kill -0 "$pid" 2>/dev/null && kill -9 "$pid"
    echo "stopped pid $pid"
  fi
done
if [ "${KEEP_DB:-0}" != 1 ] && [ "$VERIFY_DB" != "wayleaf_development" ] && [ "$VERIFY_DB" != "wayleaf_test" ]; then
  dropdb --if-exists "$VERIFY_DB" && echo "dropped database $VERIFY_DB"
fi
rm -rf "$VERIFY_DIR"
echo "evidence kept at $VERIFY_EVIDENCE"
