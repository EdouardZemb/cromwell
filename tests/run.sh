#!/usr/bin/env bash
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

pass_count=0
fail_count=0
cleanup_paths=()

cleanup() {
  local path
  for path in "${cleanup_paths[@]}"; do
    if [[ -n "$path" && -e "$path" ]]; then
      rm -rf "$path"
    fi
  done
}

trap cleanup EXIT

log_pass() {
  printf "PASS %s\n" "$1"
}

log_fail() {
  printf "FAIL %s\n" "$1" >&2
}

assert_contains() {
  local needle="$1"
  local haystack="$2"
  if [[ "$haystack" != *"$needle"* ]]; then
    printf "Expected output to contain: %s\n" "$needle" >&2
    return 1
  fi
}

assert_file_exists() {
  local file_path="$1"
  if [[ ! -e "$file_path" ]]; then
    printf "Expected file to exist: %s\n" "$file_path" >&2
    return 1
  fi
}

run_test() {
  local name="$1"
  local fn="$2"
  if "$fn"; then
    log_pass "$name"
    pass_count=$((pass_count + 1))
  else
    log_fail "$name"
    fail_count=$((fail_count + 1))
  fi
}

test_usage_help() {
  local output
  if ! output="$(bash "$root_dir/bin/cromwell.sh" --help)"; then
    printf "Help command failed\n" >&2
    return 1
  fi
  assert_contains "Usage: cromwell.sh" "$output"
}

test_scaffold_minimum_files() {
  local fixture_dir
  fixture_dir="$(mktemp -d)"
  cleanup_paths+=("$fixture_dir")

  if ! bash "$root_dir/bin/cromwell.sh" --no-git "$fixture_dir" >/dev/null; then
    printf "Scaffold command failed\n" >&2
    return 1
  fi

  local expected_paths=(
    "README.md"
    "LICENSE"
    "AGENTS.md"
    "CONTRIBUTING.md"
    "SECURITY.md"
    "Makefile"
    ".editorconfig"
    ".gitignore"
    ".pre-commit-config.yaml"
    ".github/workflows/ci.yml"
    ".github/pull_request_template.md"
    ".github/settings.yml"
    ".github/CODEOWNERS"
    ".github/ISSUE_TEMPLATE.md"
  )

  local path
  for path in "${expected_paths[@]}"; do
    assert_file_exists "$fixture_dir/$path"
  done

  local project_header
  project_header="# $(basename "$fixture_dir")"
  assert_contains "$project_header" "$(cat "$fixture_dir/README.md")"
}

main() {
  run_test "usage outputs help" test_usage_help
  run_test "scaffold creates baseline files" test_scaffold_minimum_files

  if ((fail_count > 0)); then
    printf "\n%d test(s) failed\n" "$fail_count" >&2
    exit 1
  fi

  printf "\nAll %d test(s) passed\n" "$pass_count"
}

main
