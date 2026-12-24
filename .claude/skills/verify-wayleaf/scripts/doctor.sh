#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
fail=0; ok(){ echo "ok   $*"; }; bad(){ echo "FAIL $*"; fail=1; }

pid="$(our_pid)"; owner="$(port_owner)"
alive "$pid" && ok "server pid $pid alive" || bad "no live server pid in $VERIFY_DIR/server.pid"
[ -n "$pid" ] && [ "$owner" = "$pid" ] && ok "port $VERIFY_PORT owned by our pid" || bad "port $VERIFY_PORT owner is '${owner:-nobody}', expected '$pid'"
code="$(curl -s -o /dev/null -w '%{http_code}' "$VERIFY_URL/up")"
[ "$code" = 200 ] && ok "GET /up -> 200" || bad "GET /up -> $code"
jobs="$(jobs_pid)"
alive "$jobs" && ok "jobs pid $jobs alive" || bad "no live jobs pid in $VERIFY_DIR/jobs.pid"
workers="$(psql "$QUEUE_DATABASE_URL" -Atc "select count(*) from solid_queue_processes w join solid_queue_processes s on s.id = w.supervisor_id where w.kind = 'Worker' and s.pid = ${jobs:-0}" 2>/dev/null)"
[ "${workers:-0}" -gt 0 ] && ok "jobs worker registered in $VERIFY_QUEUE_DB" || bad "no jobs worker registered in $VERIFY_QUEUE_DB"
psql "$CABLE_DATABASE_URL" -Atc "select count(*) from solid_cable_messages" >/dev/null 2>&1 && ok "cable db $VERIFY_CABLE_DB reachable" || bad "database $VERIFY_CABLE_DB unreachable"
psql "$DATABASE_URL" -Atc "select 'ok   db '||current_database()||' reachable, '||count(*)||' tables' from information_schema.tables where table_schema='public'" 2>/dev/null || bad "database $VERIFY_DB unreachable"
[ -s "$ROOT/app/assets/builds/tailwind.css" ] && ok "tailwind.css built" || bad "app/assets/builds/tailwind.css missing (run launch.sh)"
exit $fail
