#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
cd "$ROOT" && exec bundle exec ruby "$(dirname "$0")/group_form_failures.rb" "$@"
