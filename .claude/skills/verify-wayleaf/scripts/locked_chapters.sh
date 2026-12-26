#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
export VERIFY_URL_SECOND="http://127.0.0.1:$((VERIFY_PORT + 1))"
cd "$ROOT" && exec bundle exec ruby "$(dirname "$0")/locked_chapters.rb" "$@"
