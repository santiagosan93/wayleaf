# Sourced by every script, and by you before any bin/rails command against the verify instance:
#   source .claude/skills/verify-wayleaf/scripts/env.sh || exit 1
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../../../.." && pwd)"
export VERIFY_PORT="${VERIFY_PORT:-3101}"
export VERIFY_DB="${VERIFY_DB:-wayleaf_verify}"
export VERIFY_URL="http://127.0.0.1:${VERIFY_PORT}"
export VERIFY_DIR="$ROOT/tmp/verify"               # pid and server log, removed by cleanup.sh
export VERIFY_EVIDENCE="$ROOT/tmp/verify-evidence" # proof, never removed by cleanup.sh

# The user's own server and data live on port 3000 and in these databases.
if [ "$VERIFY_PORT" = 3000 ]; then echo "refusing port 3000: the user's own server" >&2; return 1 2>/dev/null || exit 1; fi
case "$VERIFY_DB" in wayleaf_development|wayleaf_test) echo "refusing database $VERIFY_DB: the user's own data" >&2; return 1 2>/dev/null || exit 1;; esac

# DATABASE_URL overrides config/database.yml, and dotenv never overrides a variable that is already set.
export RAILS_ENV=development
export DATABASE_URL="postgresql:///${VERIFY_DB}"
export PORT="$VERIFY_PORT"

# server.pid is written by the server once it boots; launcher.pid covers a server that dies before that.
our_pid() { cat "$VERIFY_DIR/server.pid" 2>/dev/null || cat "$VERIFY_DIR/launcher.pid" 2>/dev/null || true; }
port_owner() { { lsof -iTCP:"$VERIFY_PORT" -sTCP:LISTEN -nP -t 2>/dev/null || true; } | head -1; }
