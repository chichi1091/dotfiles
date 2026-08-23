#!/bin/sh
# ============================================================
# common.sh - 汎用ユーティリティ (共通ライブラリ)
# ============================================================
# 提供関数:
#   dotfiles_repo_dir    dotfiles リポジトリのルートパスを標準出力へ
#   is_darwin            macOS なら 0、それ以外は 1
#   cmd_exists <cmd>     コマンドが存在すれば 0
#   ensure_dir <dir>     ディレクトリが存在しなければ作成
#   confirm <msg>        確認プロンプト (y/N)。y なら 0
#   backup_file <file>   実ファイルをバックアップディレクトリへ退避
#   backup_dir           本日のバックアップディレクトリのパスを標準出力へ
#   run_cmd <cmd...>     コマンド実行 (DOTFILES_DEBUG=1 で内容を表示)
#
# バックアップ設計:
#   ~/dotfiles-backup/YYYY-MM-DD_HHMMSS/ へ時系列で退避する。
#   1回の bootstrap 実行中は同じタイムスタンプを共有する
#   (関連するファイルが同じディレクトリに揃い、復元が容易)。
# ============================================================

# 色定義とログ関数を読み込み (未読み込みの場合のみ)
# このファイル自身のパスを特定して隣接する lib を読み込む
#   bash: BASH_SOURCE = source されたファイル自身 (添字なしは要素0と同一)
#   zsh / 直接実行時: $0 = このファイル
_lib_self="${BASH_SOURCE:-$0}"
if [ -z "${DOTFILES_COLORS_LOADED:-}" ]; then
  # shellcheck source=scripts/lib/colors.sh
  . "${_lib_self%/*}/colors.sh"
fi
if [ -z "${DOTFILES_LOG_LOADED:-}" ]; then
  # shellcheck source=scripts/lib/log.sh
  . "${_lib_self%/*}/log.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_COMMON_LOADED:-}" ] && return 0
DOTFILES_COMMON_LOADED=1

# dotfiles リポジトリのルート: このファイルは <repo>/scripts/lib/ にある
DOTFILES_ROOT="${_lib_self%/*}/../.."
DOTFILES_ROOT="$(cd "$DOTFILES_ROOT" && pwd)"

dotfiles_repo_dir() {
  printf '%s\n' "$DOTFILES_ROOT"
}

is_darwin() {
  [ "$(uname -s)" = "Darwin" ]
}

cmd_exists() {
  command -v "$1" >/dev/null 2>&1
}

ensure_dir() {
  [ -d "$1" ] || mkdir -p "$1"
}

confirm() {
  printf '%s [y/N]: ' "$1"
  read -r answer
  case "$answer" in
    y | Y | yes | YES) return 0 ;;
    *) return 1 ;;
  esac
}

# バックアップのルートディレクトリ (backup.sh / stow.sh と共有)
DOTFILES_BACKUP_ROOT="$HOME/dotfiles-backup"

# 1回の実行中は同じバックアップディレクトリを使い回す
backup_dir() {
  if [ -z "${DOTFILES_BACKUP_DIR:-}" ]; then
    DOTFILES_BACKUP_DIR="$DOTFILES_BACKUP_ROOT/$(date '+%Y-%m-%d_%H%M%S')"
  fi
  printf '%s\n' "$DOTFILES_BACKUP_DIR"
}

# 実ファイル (シンボリックリンクでない) をバックアップへ退避する
# シンボリックリンクや存在しないファイルは何もしない
backup_file() {
  file="$1"
  if [ -e "$file" ] && [ ! -L "$file" ]; then
    dest="$(backup_dir)"
    ensure_dir "$dest"
    # ディレクトリ構造を維持して退避 (例: ~/.config/gh/config.yml)
    rel="${file#"$HOME"/}"
    ensure_dir "$dest/$(dirname "$rel")"
    mv "$file" "$dest/$rel"
    log_info "バックアップ: $file -> $dest/$rel"
  fi
}

# コマンド実行ラッパー (デバッグ時に実行内容を表示)
run_cmd() {
  log_debug "実行: $*"
  "$@"
}

# ~/.env が無ければ .env.example から生成する (値は空のまま)
# APIキーはセットアップ時に入力する運用 (リポジトリには値を入れない)
ensure_env_file() {
  if [ -f "$HOME/.env" ]; then
    # shellcheck disable=SC2088  # メッセージ内の表記のため
    log_info "~/.env は既に存在します"
    return 0
  fi
  cp "$(dotfiles_repo_dir)/.env.example" "$HOME/.env"
  chmod 600 "$HOME/.env"
  # shellcheck disable=SC2088  # メッセージ内の表記のため
  log_success "~/.env を作成しました (.env.example から / APIキーを記入してください)"
}
