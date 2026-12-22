#!/usr/bin/env bash
source "$(dirname "$0")/env.sh" || exit 1
export AI_RUN_OUT="${AI_RUN_OUT:-$VERIFY_EVIDENCE/ai-chapter-run}"
cd "$ROOT" && exec bin/rails runner "$(dirname "$0")/ai_chapter_run.rb"
