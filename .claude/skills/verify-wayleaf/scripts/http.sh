#!/usr/bin/env bash
# HTTP evidence: record request, status, headers and body for a path on the verify instance.
# Usage: scripts/http.sh <path> <evidence-subdir>     e.g. scripts/http.sh /up health-check
source "$(dirname "$0")/env.sh" || exit 1
path="${1:?path}"; sub="${2:?evidence-subdir}"
out="$VERIFY_EVIDENCE/$sub"; mkdir -p "$out"
{ echo "# GET $VERIFY_URL$path at $(date -u +%FT%TZ)"; curl -sS -D - -o "$out/body.html" -w '\nstatus=%{http_code}\n' "$VERIFY_URL$path"; } | tee "$out/http.txt"
echo "body saved: $out/body.html ($(wc -c <"$out/body.html") bytes)"
