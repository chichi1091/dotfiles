#!/bin/sh
# ============================================================
# test_helpers.sh - テスト用アサートヘルパー
# ============================================================
# 提供関数:
#   assert_eq <actual> <expected> <name>
#   assert_contains <haystack> <needle> <name>
#   assert_file_contains <file> <pattern> <name>
#   test_summary   pass/fail のサマリを表示し、fail があれば 1 を返す
#
# 使い方:
#   . tests/lib/test_helpers.sh
#   assert_eq "a" "a" "等価チェック"
#   test_summary || exit 1
# ============================================================

if [ -z "${DOTFILES_LOG_LOADED:-}" ]; then
  _lib_self="${BASH_SOURCE:-$0}"
  # shellcheck source=scripts/lib/log.sh
  . "${_lib_self%/*}/../../scripts/lib/log.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_TEST_HELPERS_LOADED:-}" ] && return 0
DOTFILES_TEST_HELPERS_LOADED=1

TESTS_PASSED=0
TESTS_FAILED=0

assert_eq() {
  if [ "$1" = "$2" ]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    log_success "$3"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    log_error "$3"
    printf '  期待値: %s\n  実際  : %s\n' "$2" "$1" >&2
  fi
}

assert_contains() {
  case "$1" in
    *"$2"*)
      TESTS_PASSED=$((TESTS_PASSED + 1))
      log_success "$3"
      ;;
    *)
      TESTS_FAILED=$((TESTS_FAILED + 1))
      log_error "$3"
      printf '  %s に %s が含まれていません\n' "$1" "$2" >&2
      ;;
  esac
}

assert_file_contains() {
  if grep -q "$2" "$1" 2>/dev/null; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    log_success "$3"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    log_error "$3"
    printf '  %s にパターン %s がありません\n' "$1" "$2" >&2
  fi
}

test_summary() {
  log_step "テスト結果"
  log_info "合格: $TESTS_PASSED / 不合格: $TESTS_FAILED"
  [ "$TESTS_FAILED" -eq 0 ]
}
