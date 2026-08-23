#!/bin/sh
# ============================================================
# unlink.sh - stow パッケージのリンクを解除する
# ============================================================
# リンクのみを解除する (リポジトリのファイルは変更しない)
# Harness 生成物 (~/.claude/CLAUDE.md 等) は stow 管理外のため残る
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/stow.sh
. "$SCRIPT_DIR/lib/stow.sh"

stow_remove
log_info "Harness 生成物 (~/.claude/CLAUDE.md 等) は stow 管理外のため残ります"
