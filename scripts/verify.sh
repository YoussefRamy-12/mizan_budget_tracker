#!/usr/bin/env bash
set -uo pipefail

passed=()
run_step() {
  local label="$1"
  shift
  printf '\nRUN  %s\n' "$label"
  if "$@"; then
    passed+=("[PASS] $label")
    printf '[PASS] %s\n' "$label"
  else
    local status=$?
    printf '\n========== VERIFY SUMMARY ==========\n'
    printf '%s\n' "${passed[@]}"
    printf '[FAIL] %s (exit code %s)\n' "$label" "$status"
    printf '[FAIL] Verification stopped at the first failing step.\n'
    exit "$status"
  fi
}

run_step 'flutter pub get' flutter pub get
run_step 'dart format --set-exit-if-changed --output=none lib test' dart format --set-exit-if-changed --output=none lib test
run_step 'flutter analyze' flutter analyze
run_step 'flutter test' flutter test
run_step 'flutter build web --release --base-href /' flutter build web --release --base-href /

printf '\n========== VERIFY SUMMARY ==========\n'
printf '%s\n' "${passed[@]}"
printf '[PASS] All verification steps completed.\n'
