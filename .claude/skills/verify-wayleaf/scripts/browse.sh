#!/usr/bin/env bash
# Usage: scripts/browse.sh <path> <evidence-subdir> [css-selector-to-wait-for]
source "$(dirname "$0")/env.sh" || exit 1
cd "$ROOT" && exec bundle exec ruby "$(dirname "$0")/browse.rb" "$@"
