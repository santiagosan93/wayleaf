#!/usr/bin/env bash
# Start a Wayleaf instance for verification: own port, own database, from empty.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$ROOT"
mkdir -p "$VERIFY_DIR" "$VERIFY_EVIDENCE"

if [ "$VERIFY_PORT" = "3000" ]; then echo "refusing port 3000 (user's own server)"; exit 1; fi
if [ -f "$VERIFY_DIR/server.pid" ] && kill -0 "$(cat "$VERIFY_DIR/server.pid")" 2>/dev/null; then
  echo "already running as pid $(cat "$VERIFY_DIR/server.pid") (started by a previous verify run); run cleanup.sh first for a clean slate"; exit 1
fi
if lsof -iTCP:"$VERIFY_PORT" -sTCP:LISTEN -nP >/dev/null 2>&1; then
  echo "port $VERIFY_PORT is owned by someone else; pick another with VERIFY_PORT=<n>"; exit 1
fi

# DATABASE_URL overrides config/database.yml for this process only and wins over .env (dotenv never overrides).
export DATABASE_URL="postgresql:///${VERIFY_DB}"
export RAILS_ENV=development
export PORT="$VERIFY_PORT"

bin/rails db:prepare                # creates wayleaf_verify, loads schema, runs db/seeds.rb
bin/rails tailwindcss:build         # app/assets/builds/tailwind.css, so pages are styled without the watcher

rm -f "$VERIFY_DIR/server.pid"
nohup bin/rails server -b 127.0.0.1 -p "$VERIFY_PORT" -P "$VERIFY_DIR/server.pid" >"$VERIFY_DIR/server.log" 2>&1 &
echo $! >"$VERIFY_DIR/launcher.pid"

# Ready = /up is 200 AND the root page renders (proves DB-backed boot, not just a listening socket).
for _ in $(seq 1 60); do
  if curl -fsS -o /dev/null "$VERIFY_URL/up" 2>/dev/null && curl -fsS -o /dev/null "$VERIFY_URL/" 2>/dev/null; then
    echo "READY $VERIFY_URL pid=$(cat "$VERIFY_DIR/server.pid") db=$VERIFY_DB"; exit 0
  fi
  sleep 1
done
echo "NOT READY after 60s; tail of log:"; tail -30 "$VERIFY_DIR/server.log"; exit 1
