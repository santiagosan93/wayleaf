# Sourced by the other scripts. Single source of truth for the verification instance.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../../../.." && pwd)"
export VERIFY_PORT="${VERIFY_PORT:-3101}"          # never 3000: the user may run their own server there
export VERIFY_DB="${VERIFY_DB:-wayleaf_verify}"    # never wayleaf_development
export VERIFY_URL="http://127.0.0.1:${VERIFY_PORT}"
export VERIFY_DIR="$ROOT/tmp/verify"               # scratch state (pid, server log); removed by cleanup
export VERIFY_EVIDENCE="$ROOT/tmp/verify-evidence" # proof artifacts; cleanup never touches this
