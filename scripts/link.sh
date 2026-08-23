#!/bin/sh
# ============================================================
# link.sh - stow パッケージを $HOME へリンクする
# ============================================================
# 競合する実ファイルは ~/dotfiles-backup/ へ退避してからリンクする
# (bootstrap の stow 工程のみを単体実行したい場合に利用)
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/stow.sh
. "$SCRIPT_DIR/lib/stow.sh"

stow_prepare
stow_apply
log_info "確認: make doctor"
