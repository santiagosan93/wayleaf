#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
export VERIFY_URL_SECOND="http://127.0.0.1:$((VERIFY_PORT + 1))"
export BOOKS_DIR="${BOOKS_DIR:-$ROOT/tmp/books}"
cd "$ROOT" && exec bundle exec ruby "$(dirname "$0")/add_book.rb" "$@"
