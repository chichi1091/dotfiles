#!/bin/sh
# shellcheck disable=SC2034
# ============================================================
# colors.sh - ターミナル出力の色定義 (共通ライブラリ)
# ============================================================
# SC2034 を抑制: このファイルで定義する変数は
# source した側のスクリプト (log.sh, doctor.sh 等) で使用される
#
# 使用例:
#   . "$(dirname "$0")/lib/colors.sh"
#   printf '%s\n' "${COLOR_GREEN}OK${COLOR_RESET}"
#
# 注意:
#   - パイプやリダイレクト先では自動的に無効化される
#   - NO_COLOR 環境変数が設定されている場合は無効化される
#     (https://no-color.org/)
# ============================================================

# 既に読み込み済みなら再読み込みしない (二重定義の防止)
[ -n "${DOTFILES_COLORS_LOADED:-}" ] && return 0
DOTFILES_COLORS_LOADED=1

# 色が有効か判定: TTY でない、または NO_COLOR 設定時は無効
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  COLOR_RESET='\033[0m'
  COLOR_RED='\033[31m'
  COLOR_GREEN='\033[32m'
  COLOR_YELLOW='\033[33m'
  COLOR_BLUE='\033[34m'
  COLOR_MAGENTA='\033[35m'
  COLOR_CYAN='\033[36m'
  COLOR_BOLD='\033[1m'
  COLOR_DIM='\033[2m'
else
  COLOR_RESET=''
  COLOR_RED=''
  COLOR_GREEN=''
  COLOR_YELLOW=''
  COLOR_BLUE=''
  COLOR_MAGENTA=''
  COLOR_CYAN=''
  COLOR_BOLD=''
  COLOR_DIM=''
fi

# 記号定義 (doctor 等の診断表示で使用)
MARK_OK='✓'
MARK_WARN='⚠'
MARK_ERROR='✗'
