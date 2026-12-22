#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
export BOOKS_DIR="${BOOKS_DIR:-$ROOT/tmp/books}"
cd "$ROOT" && exec bundle exec ruby "$(dirname "$0")/reading_group_layout.rb" "$@"
