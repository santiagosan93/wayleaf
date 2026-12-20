#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
path="${1:?path}"; sub="${2:?evidence-subdir}"
out="$VERIFY_EVIDENCE/$sub"; mkdir -p "$out"
{ echo "# GET $VERIFY_URL$path at $(date -u +%FT%TZ)"; curl -sS -D - -o "$out/body.html" -w '\nstatus=%{http_code}\n' "$VERIFY_URL$path"; } | tee "$out/http.txt"
echo "body saved: $out/body.html ($(wc -c <"$out/body.html") bytes)"
