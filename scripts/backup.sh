#!/bin/sh
# ============================================================
# backup.sh - 管理対象ファイルのバックアップと復元
# ============================================================
# 使い方:
#   backup.sh               バックアップ (現状のスナップショット / 状態を変えない)
#   backup.sh list          バックアップ一覧
#   backup.sh restore [dir] 復元 (dir 省略時は最新 / 将来 rollback.sh が利用)
#
# 対象: stow パッケージの管理ファイル + Harness 生成物の配置先
#       (symlink は dotfiles への参照であり実体ではないため対象外)
# 保存先: ~/dotfiles-backup/YYYY-MM-DD_HHMMSS[-N]/
#         (bootstrap/stow の退避と同じルートへ時系列で蓄積される)
# ============================================================
set -eu

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib/common.sh
. "$SCRIPT_DIR/lib/common.sh"
# shellcheck source=scripts/lib/stow.sh
. "$SCRIPT_DIR/lib/stow.sh"
# shellcheck source=scripts/lib/manifest.sh
. "$SCRIPT_DIR/lib/manifest.sh"

manifest_load "$(dotfiles_repo_dir)/harness/manifest.yaml"

# 直近のバックアップ先 (cmd_backup が設定する)
BACKUP_LAST=""

# managed_targets: バックアップ対象の絶対パス一覧を出力
managed_targets() {
  # 1) stow パッケージの管理ファイル
  for _mt_pkg in $STOW_PACKAGES; do
    stow_pkg_files "$_mt_pkg" | while IFS= read -r _mt_f; do
      stow_target_for "$_mt_pkg" "$_mt_f"
    done
  done
  # 2) Harness 生成物の配置先 (manifest の sync dest)
  manifest_entries sync | while IFS= read -r _mt_entry; do
    [ -n "$_mt_entry" ] || continue
    _mt_dst="$(entry_get "$_mt_entry" dest:)"
    [ -n "$_mt_dst" ] || continue
    case "$_mt_dst" in
      "~"*) _mt_dst="$HOME${_mt_dst#\~}" ;;
    esac
    case "$_mt_dst" in
      */)
        # ディレクトリ型 dest: 配下のファイルを個別に対象化
        if [ -d "$_mt_dst" ]; then
          find "$_mt_dst" -type f ! -name '.DS_Store' | sort
        fi
        ;;
      *)
        if [ -f "$_mt_dst" ]; then
          printf '%s\n' "$_mt_dst"
        fi
        ;;
    esac
  done
}

# cmd_backup: 現状の管理対象実ファイルをコピーで保存 (移動しない)
cmd_backup() {
  _cb_base="$DOTFILES_BACKUP_ROOT/$(date '+%Y-%m-%d_%H%M%S')"
  _cb_dest="$_cb_base"
  _cb_i=1
  while [ -d "$_cb_dest" ]; do
    _cb_i=$((_cb_i + 1))
    _cb_dest="$_cb_base-$_cb_i"
  done

  _cb_files=0
  while IFS= read -r _cb_t; do
    [ -n "$_cb_t" ] || continue
    # symlink は dotfiles / 生成物への参照であり実体ではない
    if [ -f "$_cb_t" ] && [ ! -L "$_cb_t" ]; then
      _cb_rel="${_cb_t#"$HOME"/}"
      ensure_dir "$_cb_dest/$(dirname "$_cb_rel")"
      cp -p "$_cb_t" "$_cb_dest/$_cb_rel"
      _cb_files=$((_cb_files + 1))
    fi
  done <<EOF
$(managed_targets)
EOF

  if [ "$_cb_files" -gt 0 ]; then
    log_success "バックアップ: $_cb_files 件 -> $_cb_dest"
    BACKUP_LAST="$_cb_dest"
  else
    # 空ディレクトリを残さない
    rmdir "$_cb_dest" 2>/dev/null || true
    log_warn "バックアップ対象がありません (実ファイルが存在しません)"
  fi
}

# cmd_list: バックアップ一覧を表示
cmd_list() {
  if [ ! -d "$DOTFILES_BACKUP_ROOT" ]; then
    log_info "バックアップはまだありません"
    return 0
  fi
  log_step "バックアップ一覧 ($DOTFILES_BACKUP_ROOT)"
  find "$DOTFILES_BACKUP_ROOT" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | sort |
    while IFS= read -r _cl_d; do
      _cl_n="$(find "$_cl_d" -type f ! -path '*/.dotfiles-notes/*' | wc -l | tr -d ' ')"
      printf '  %s (%s 件)\n' "$_cl_d" "$_cl_n"
    done
}

# cmd_restore [dir]: バックアップから復元
cmd_restore() {
  _cr_src="${1:-}"
  if [ -z "$_cr_src" ]; then
    _cr_src="$(find "$DOTFILES_BACKUP_ROOT" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | sort | tail -n 1)"
  else
    case "$_cr_src" in
      /*) ;;
      *) _cr_src="$DOTFILES_BACKUP_ROOT/$_cr_src" ;;
    esac
  fi
  if [ ! -d "$_cr_src" ]; then
    log_error "バックアップディレクトリが見つかりません: ${_cr_src:-"(なし)"}"
    exit 1
  fi

  _cr_files="$(find "$_cr_src" -type f ! -path '*/.dotfiles-notes/*' | sort)"
  _cr_n="$(printf '%s\n' "$_cr_files" | grep -c . || true)"
  log_info "復元元: $_cr_src ($_cr_n 件)"

  confirm "現在の状態をこのバックアップで上書きしますか?" || {
    log_info "復元を中止しました"
    exit 0
  }

  # 安全のため復元前の現状をスナップショットしておく
  log_info "復元前に現在の状態をバックアップします"
  cmd_backup
  [ -n "$BACKUP_LAST" ] && log_info "スナップショット: $BACKUP_LAST"

  _cr_ok=0
  _cr_fail=0
  while IFS= read -r _cr_f; do
    [ -n "$_cr_f" ] || continue
    _cr_rel="${_cr_f#"$_cr_src"/}"
    _cr_dst="$HOME/$_cr_rel"
    ensure_dir "$(dirname "$_cr_dst")"
    # symlink を介した書き込みはリンク先の実体 (リポジトリ) を破壊するため
    # 先にリンクを解除してからコピーする
    if [ -L "$_cr_dst" ]; then
      rm -f "$_cr_dst"
    fi
    if cp -p "$_cr_f" "$_cr_dst"; then
      _cr_ok=$((_cr_ok + 1))
    else
      _cr_fail=$((_cr_fail + 1))
      log_error "復元失敗: $_cr_dst"
    fi
  done <<EOF
$_cr_files
EOF

  log_success "復元: $_cr_ok 件 (失敗: $_cr_fail 件)"
  log_info "stow 管理ファイルを復元した場合は make link でリンクし直してください"
  [ "$_cr_fail" -eq 0 ]
}

usage() {
  printf '使い方: backup.sh [backup|list|restore [dir]]\n'
}

case "${1:-backup}" in
  backup) cmd_backup ;;
  list) cmd_list ;;
  restore)
    shift
    cmd_restore "${1:-}"
    ;;
  *)
    usage
    exit 1
    ;;
esac
