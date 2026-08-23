#!/bin/sh
# ============================================================
# run_tests.sh - テストランナー
# ============================================================
# 使い方:
#   tests/run_tests.sh            全テストスイートを実行
#   tests/run_tests.sh --update   Golden 期待値を更新してから実行
#
# スイート構成 (追加のテストは tests/*_test.sh へ追加する):
#   golden_test.sh    Renderer Golden Test
#   parser_test.sh    Manifest Parser Test
#   pipeline_test.sh  Harness Pipeline Test
#   (将来: adapter_test.sh)
# ============================================================
set -eu

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/log.sh
. "$TESTS_DIR/../scripts/lib/log.sh"

if [ "${1:-}" = "--update" ]; then
  export GOLDEN_UPDATE=1
  log_warn "Golden 期待値を更新モードで実行します"
fi

SUITES="golden_test.sh parser_test.sh pipeline_test.sh"
failures=0

for suite in $SUITES; do
  if [ ! -f "$TESTS_DIR/$suite" ]; then
    log_warn "テストスイートが見つかりません: $suite (スキップ)"
    continue
  fi
  if ! sh "$TESTS_DIR/$suite"; then
    failures=$((failures + 1))
    log_error "スイート失敗: $suite"
  fi
done

log_step "ランナー結果"
if [ "$failures" -gt 0 ]; then
  log_error "失敗したスイート: $failures 件"
  exit 1
fi
log_success "全スイート合格"
