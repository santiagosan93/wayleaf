ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../../../.." && pwd)"
export VERIFY_PORT="${VERIFY_PORT:-3101}"
case "${VERIFY_DB:-}" in *_"$VERIFY_PORT") ;; *) VERIFY_DB="wayleaf_verify_${VERIFY_PORT}" ;; esac
export VERIFY_DB
export VERIFY_URL="http://127.0.0.1:${VERIFY_PORT}"
case "${VERIFY_DIR:-}" in */"$VERIFY_PORT") ;; *) VERIFY_DIR="$ROOT/tmp/verify/$VERIFY_PORT" ;; esac
export VERIFY_DIR
export VERIFY_EVIDENCE="${VERIFY_EVIDENCE:-$ROOT/tmp/verify-evidence}"
export BOOKS_DIR="${BOOKS_DIR:-$ROOT/tmp/books}"

if [ "$VERIFY_PORT" = 3000 ]; then echo "refusing port 3000: the user's own server" >&2; return 1 2>/dev/null || exit 1; fi
case "$VERIFY_DB" in wayleaf_development|wayleaf_test) echo "refusing database $VERIFY_DB: the user's own data" >&2; return 1 2>/dev/null || exit 1;; esac

export RAILS_ENV=development
export DATABASE_URL="postgresql:///${VERIFY_DB}"
export PORT="$VERIFY_PORT"

our_pid() { cat "$VERIFY_DIR/server.pid" 2>/dev/null || cat "$VERIFY_DIR/launcher.pid" 2>/dev/null || true; }
jobs_pid() { cat "$VERIFY_DIR/jobs.pid" 2>/dev/null || true; }
alive() { [ -n "${1:-}" ] && kill -0 "$1" 2>/dev/null; }
drop_database() { dropdb --if-exists "$VERIFY_DB" && echo "dropped database $VERIFY_DB"; }
port_owner() { { lsof -iTCP:"$VERIFY_PORT" -sTCP:LISTEN -nP -t 2>/dev/null || true; } | head -1; }
