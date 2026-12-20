#!/usr/bin/env bash
# Read-only: is this instance ours, healthy, and worth driving? Exit 0 = yes.
source "$(dirname "$0")/env.sh"
fail=0; ok(){ echo "ok   $*"; }; bad(){ echo "FAIL $*"; fail=1; }

pid="$(cat "$VERIFY_DIR/server.pid" 2>/dev/null)"
[ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && ok "server pid $pid alive" || bad "no live server pid in $VERIFY_DIR/server.pid"
owner="$(lsof -iTCP:"$VERIFY_PORT" -sTCP:LISTEN -nP -t 2>/dev/null | head -1)"
[ -n "$pid" ] && [ "$owner" = "$pid" ] && ok "port $VERIFY_PORT owned by our pid" || bad "port $VERIFY_PORT owner is '${owner:-nobody}', expected '$pid'"
code="$(curl -s -o /dev/null -w '%{http_code}' "$VERIFY_URL/up")"
[ "$code" = 200 ] && ok "GET /up -> 200" || bad "GET /up -> $code"
code="$(curl -s -o /dev/null -w '%{http_code}' "$VERIFY_URL/")"
[ "$code" = 200 ] && ok "GET / -> 200" || bad "GET / -> $code"
psql -d "$VERIFY_DB" -Atc "select 'ok   db '||current_database()||' reachable, '||count(*)||' tables' from information_schema.tables where table_schema='public'" 2>/dev/null || bad "database $VERIFY_DB unreachable"
[ -s "$ROOT/app/assets/builds/tailwind.css" ] && ok "tailwind.css built" || bad "app/assets/builds/tailwind.css missing (run launch.sh)"
exit $fail
