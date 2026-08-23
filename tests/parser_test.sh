#!/bin/sh
# ============================================================
# parser_test.sh - Manifest Parser Test
# ============================================================
# scripts/lib/manifest.sh の仕様を固定するユニットテスト。
# 正常 manifest (test.yaml) と破損 manifest (broken.yaml) の
# 両方で挙動を検証する。
# ============================================================
set -eu

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tests/lib/test_helpers.sh
. "$TESTS_DIR/lib/test_helpers.sh"
# shellcheck source=scripts/lib/manifest.sh
. "$TESTS_DIR/../scripts/lib/manifest.sh"

FIXTURES="$TESTS_DIR/fixtures/manifest"

log_step "Manifest Parser Test"

# --- 正常系 ----------------------------------------------------
manifest_load "$FIXTURES/test.yaml"
assert_eq "$(manifest_version)" "2.5.1" \
  "manifest_version: version 値を取得できる"

assert_eq "$(manifest_list directories | tr '\n' ' ')" "rules agents " \
  "manifest_list: ディレクトリ一覧を取得できる"

assert_eq "$(manifest_list adapters | tr '\n' ' ')" "claude codex " \
  "manifest_list: アダプタ一覧を取得できる"

entries="$(manifest_entries sync)"
n="$(printf '%s\n' "$entries" | grep -c .)"
assert_eq "$n" "2" "manifest_entries: sync エントリ数"

first="$(printf '%s\n' "$entries" | head -n 1)"
assert_eq "$(entry_get "$first" source:)" "rules/" \
  "entry_get: source を取得できる"
assert_eq "$(entry_get "$first" renderer:)" "claude-md" \
  "entry_get: renderer を取得できる"
assert_eq "$(entry_get "$first" adapter:)" "claude" \
  "entry_get: adapter を取得できる"
# shellcheck disable=SC2088  # manifest の期待値リテラルのため
assert_eq "$(entry_get "$first" dest:)" "~/.claude/CLAUDE.md" \
  "entry_get: dest を取得できる"

# --- 異常系: 破損 manifest --------------------------------------
manifest_load "$FIXTURES/broken.yaml"
assert_eq "$(manifest_version)" "" \
  "破損manifest: version 無しは空文字を返す"

broken_entry="$(manifest_entries sync | head -n 1)"
assert_eq "$(entry_get "$broken_entry" source:)" "" \
  "破損manifest: 無いキーは空文字を返す"
assert_eq "$(entry_get "$broken_entry" renderer:)" "claude-md" \
  "破損manifest: 存在するキーは取得できる"

# --- 異常系: 存在しない manifest --------------------------------
if manifest_load "$FIXTURES/not-exist.yaml" 2>/dev/null; then
  TESTS_FAILED=$((TESTS_FAILED + 1))
  log_error "存在しないmanifest: 読み込みが失敗しない"
else
  TESTS_PASSED=$((TESTS_PASSED + 1))
  log_success "存在しないmanifest: 読み込みが失敗する (exit 非0)"
fi

test_summary
