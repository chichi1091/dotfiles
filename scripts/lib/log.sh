#!/bin/sh
# ============================================================
# log.sh - ログ出力の共通化 (共通ライブラリ)
# ============================================================
# 提供関数:
#   log_info    <メッセージ>   情報 (青)
#   log_success <メッセージ>   成功 (緑 + ✓)
#   log_warn    <メッセージ>   警告 (黄 + ⚠)
#   log_error   <メッセージ>   エラー (赤 + ✗、stderr へ出力)
#   log_step    <メッセージ>   処理ステップの見出し (太字)
#   log_debug   <メッセージ>   デバッグ (DOTFILES_DEBUG=1 の時のみ出力)
#
# 使用例:
#   . "$(dirname "$0")/lib/log.sh"
#   log_info "インストールを開始します"
#   log_error "ファイルが見つかりません"
#
# エラー時に関数を終了させたい場合は log_error を呼ぶ側で
#   log_error "..." || exit 1
# とする (このライブラリ自体は exit しない)
# ============================================================

# このファイル自身のパスを特定して隣接する colors.sh を読み込む
#   bash: BASH_SOURCE = source されたファイル自身 (添字なしは要素0と同一)
#   zsh / 直接実行時: $0 = このファイル
_lib_self="${BASH_SOURCE:-$0}"
if [ -z "${DOTFILES_COLORS_LOADED:-}" ]; then
  # shellcheck source=scripts/lib/colors.sh
  . "${_lib_self%/*}/colors.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_LOG_LOADED:-}" ] && return 0
DOTFILES_LOG_LOADED=1

log_info() {
  printf "${COLOR_BLUE}==>${COLOR_RESET} %s\n" "$1"
}

log_success() {
  printf "${COLOR_GREEN}${MARK_OK}${COLOR_RESET} %s\n" "$1"
}

log_warn() {
  printf "${COLOR_YELLOW}${MARK_WARN}${COLOR_RESET} %s\n" "$1"
}

log_error() {
  # エラーは stderr へ出力 (リダイレクト・パイプで分離できるように)
  printf "${COLOR_RED}${MARK_ERROR} %s${COLOR_RESET}\n" "$1" >&2
}

log_step() {
  printf "\n${COLOR_BOLD}%s${COLOR_RESET}\n" "$1"
}

log_debug() {
  if [ -n "${DOTFILES_DEBUG:-}" ]; then
    printf "${COLOR_DIM}[debug] %s${COLOR_RESET}\n" "$1"
  fi
}

# 完了等、目立たせたいメッセージの罫線バナー
log_banner() {
  printf "\n==================================\n%s\n==================================\n" "$1"
}
