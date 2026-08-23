#!/bin/sh
# ============================================================
# harness-export.sh - harness/ からプロジェクトへの配布 (雛形)
# ============================================================
# ステータス: 未実装 (Phase 2 以降で実装予定)
#
# 実装予定の仕様:
#   使い方:  harness-export.sh <プロジェクトのルートパス>
#   動作:
#     1. manifest.yaml の export セクションを読み込む
#     2. 各ツール向けに rules/ をレンダリングして配置する
#        - cursor   -> .cursor/rules/*.mdc
#        - windsurf -> .windsurf/rules.md
#        - roo      -> .roo/rules/
#     3. AGENTS.md が存在しない場合のみ templates/ から雛形を配置する
#   方針:
#     - 生成物はプロジェクト側へコミットする (チーム共有のため)
#     - 既存ファイルを上書きしない (冪等性)
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"

log_error "このスクリプトは未実装です (雛形)"
log_info "実装予定: harness-export.sh <プロジェクトのルートパス>"
log_info "詳細: scripts/harness-export.sh のヘッダーコメントを参照"
exit 1
