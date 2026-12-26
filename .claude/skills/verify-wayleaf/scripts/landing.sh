#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
sub="${1:-landing}"
cd "$ROOT" && SIGN_IN=false "$(dirname "$0")/text_widths.sh" "$sub/widths" landing / && exec bundle exec ruby "$(dirname "$0")/landing.rb" "$sub"
