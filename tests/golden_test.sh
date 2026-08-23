#!/bin/sh
# ============================================================
# golden_test.sh - Renderer Golden Test
# ============================================================
# fixture (tests/fixtures/harness/) を各 renderer へ入力し、
# 生成物を tests/golden/*.expected と比較する。
#
# パス正規化: 絶対パス (REPO 固有部分) を {{FIXTURES}} へ置換してから
# 比較するため、どのマシン / clone 先でも同じ結果になる。
#
# 期待値の更新: tests/run_tests.sh --update
# ============================================================
set -eu

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=tests/lib/test_helpers.sh
. "$TESTS_DIR/lib/test_helpers.sh"
# renderers は common.sh の関数 (ensure_dir, log_*) に依存するため先に読む
# shellcheck source=scripts/lib/common.sh
. "$TESTS_DIR/../scripts/lib/common.sh"
# shellcheck source=scripts/lib/renderers/_common.sh
. "$TESTS_DIR/../scripts/lib/renderers/_common.sh"
# shellcheck source=scripts/lib/renderers/claude-md.sh
. "$TESTS_DIR/../scripts/lib/renderers/claude-md.sh"
# shellcheck source=scripts/lib/renderers/gemini-md.sh
. "$TESTS_DIR/../scripts/lib/renderers/gemini-md.sh"
# shellcheck source=scripts/lib/renderers/agents-md.sh
. "$TESTS_DIR/../scripts/lib/renderers/agents-md.sh"
# shellcheck source=scripts/lib/renderers/claude-agent.sh
. "$TESTS_DIR/../scripts/lib/renderers/claude-agent.sh"
# shellcheck source=scripts/lib/renderers/claude-command.sh
. "$TESTS_DIR/../scripts/lib/renderers/claude-command.sh"
# shellcheck source=scripts/lib/renderers/gemini-command.sh
. "$TESTS_DIR/../scripts/lib/renderers/gemini-command.sh"

FIXTURES="$TESTS_DIR/fixtures/harness"
GOLDEN="$TESTS_DIR/golden"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

UPDATE="${GOLDEN_UPDATE:-0}"

# normalize <file>: 環境依存部分をプレースホルダへ置換
normalize() {
  sed "s|$FIXTURES|{{FIXTURES}}|g" "$1"
}

# check <name> <actual_file>: 期待値と比較 (or 更新)
check() {
  _gt_name="$1"
  _gt_actual="$2"
  _gt_expected="$GOLDEN/$_gt_name.expected"
  _gt_norm="$WORK/.normalized"
  normalize "$_gt_actual" >"$_gt_norm"
  if [ "$UPDATE" -eq 1 ] || [ ! -f "$_gt_expected" ]; then
    cp "$_gt_norm" "$_gt_expected"
    log_info "期待値を更新: $_gt_name"
    TESTS_PASSED=$((TESTS_PASSED + 1))
    return 0
  fi
  if cmp -s "$_gt_norm" "$_gt_expected"; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    log_success "golden: $_gt_name"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    log_error "golden: $_gt_name (差分あり)"
    diff -u "$_gt_expected" "$_gt_norm" >&2 || true
  fi
}

log_step "Renderer Golden Test"

# 各 renderer を fixture で実行
render_claude_md "$FIXTURES" "rules/" "$WORK/claude/CLAUDE.md"
check claude-md "$WORK/claude/CLAUDE.md"

render_gemini_md "$FIXTURES" "rules/" "$WORK/gemini/GEMINI.md"
check gemini-md "$WORK/gemini/GEMINI.md"

render_agents_md "$FIXTURES" "rules/" "$WORK/codex/AGENTS.md"
check agents-md "$WORK/codex/AGENTS.md"

render_claude_agent "$FIXTURES" "agents/" "$WORK/claude/agents"
check claude-agent "$WORK/claude/agents/sample.md"

render_claude_command "$FIXTURES" "workflows/" "$WORK/claude/commands"
check claude-command "$WORK/claude/commands/sample.md"

render_gemini_command "$FIXTURES" "workflows/" "$WORK/gemini/commands"
check gemini-command "$WORK/gemini/commands/sample.toml"

# 生成物の形式検証 (golden とは別の特性チェック)
assert_file_contains "$WORK/claude/CLAUDE.md" "v9.9.9-test" \
  "claude-md: fixture の VERSION (9.9.9-test) を使用する"
assert_file_contains "$WORK/codex/AGENTS.md" "fixture 用のサンプルルール" \
  "agents-md: Front Matter を剥離し本文が連結される"
if grep -q "^id:" "$WORK/codex/AGENTS.md"; then
  TESTS_FAILED=$((TESTS_FAILED + 1))
  log_error "agents-md: Front Matter が残存している"
else
  TESTS_PASSED=$((TESTS_PASSED + 1))
  log_success "agents-md: Front Matter は剥離される"
fi
assert_file_contains "$WORK/claude/agents/sample.md" "name: sample" \
  "claude-agent: name フィールドを生成する"

test_summary
