#!/bin/sh
# ============================================================
# stow.sh - GNU Stow 操作の共通ライブラリ
# ============================================================
# 提供関数:
#   stow_pkg_files <pkg>   パッケージ内のファイル一覧 (絶対パス)
#   stow_target_for <pkg> <file>  $HOME 側の対応パス
#   stow_prepare           stow 前の競合解消 (実ファイル退避 / 外部link記録)
#   stow_apply             全パッケージを $HOME へリンク (restow)
#   stow_remove            全パッケージのリンクを解除
#
# 設計メモ:
#   - --no-folding を指定する (ディレクトリ折りたたみを無効化)。
#     AI ツールは設定ディレクトリへ実ファイルを書き込むため、
#     折りたたまれた symlink を介してリポジトリ内へ書き込まれる事故を防ぐ。
#   - 空パッケージはスキップする (stow がエラーになるため)。
# ============================================================

# 依存ライブラリを読み込み (未読み込みの場合のみ)
if [ -z "${DOTFILES_COMMON_LOADED:-}" ]; then
  _lib_self="${BASH_SOURCE:-$0}"
  # shellcheck source=scripts/lib/common.sh
  . "${_lib_self%/*}/common.sh"
fi

# 既に読み込み済みなら関数定義をスキップ (二重定義の防止)
[ -n "${DOTFILES_STOW_LOADED:-}" ] && return 0
DOTFILES_STOW_LOADED=1

# stow パッケージ一覧 (= リポジトリ直下のディレクトリ)
STOW_PACKAGES="zsh git ssh config claude codex gemini opencode"

# stow_pkg_files <pkg>: パッケージ内の管理ファイル一覧を絶対パスで出力
stow_pkg_files() {
  _spf_dir="$(dotfiles_repo_dir)/$1"
  [ -d "$_spf_dir" ] || return 0
  find "$_spf_dir" -type f ! -name '.DS_Store' | sort
}

# stow_target_for <pkg> <file>: ファイルの $HOME 側の対応パス
stow_target_for() {
  printf '%s/%s\n' "$HOME" "${2#"$(dotfiles_repo_dir)/$1/"}"
}

# stow_prepare: stow 実行前に競合を解消する
#   - 実ファイル        -> backup_file() で退避 (移動)
#   - 自リポジトリへの symlink -> そのまま (restow が処理)
#   - 外部への symlink  -> 記録してからリンク削除 (リンク先は無傷)
stow_prepare() {
  _spr_repo="$(dotfiles_repo_dir)"
  _spr_moved=0
  _spr_removed=0
  for _spr_pkg in $STOW_PACKAGES; do
    while IFS= read -r _spr_f; do
      [ -n "$_spr_f" ] || continue
      _spr_t="$(stow_target_for "$_spr_pkg" "$_spr_f")"
      if [ -e "$_spr_t" ] && [ ! -L "$_spr_t" ]; then
        backup_file "$_spr_t"
        _spr_moved=$((_spr_moved + 1))
      elif [ -L "$_spr_t" ]; then
        _spr_res="$(readlink -f "$_spr_t" 2>/dev/null || printf '%s' "$_spr_t")"
        case "$_spr_res" in
          "$_spr_repo"*) ;;
          *)
            _spr_notes="$(backup_dir)/.dotfiles-notes"
            ensure_dir "$_spr_notes"
            printf '%s -> %s\n' "$_spr_t" "$_spr_res" >>"$_spr_notes/removed-symlinks.txt"
            log_warn "外部symlinkを置き換えます: $_spr_t -> $_spr_res"
            rm -f "$_spr_t"
            _spr_removed=$((_spr_removed + 1))
            ;;
        esac
      fi
    done <<EOF
$(stow_pkg_files "$_spr_pkg")
EOF
  done
  if [ "$_spr_moved" -gt 0 ] || [ "$_spr_removed" -gt 0 ]; then
    log_info "退避: $_spr_moved 件 / symlink置換: $_spr_removed 件 -> $(backup_dir)"
  else
    log_info "退避対象なし (競合はありません)"
  fi
}

# stow_apply: 全パッケージを $HOME へリンクする (冪等: restow)
stow_apply() {
  _sa_repo="$(dotfiles_repo_dir)"
  if ! cmd_exists stow; then
    log_error "stow がインストールされていません (brew install stow)"
    return 1
  fi
  _sa_applied=0
  for _sa_pkg in $STOW_PACKAGES; do
    _sa_n="$(stow_pkg_files "$_sa_pkg" | wc -l | tr -d ' ')"
    [ "$_sa_n" -gt 0 ] || continue
    if _sa_out="$(stow --dir="$_sa_repo" --target="$HOME" --no-folding --restow "$_sa_pkg" 2>&1)"; then
      log_success "stow: $_sa_pkg ($_sa_n files)"
      _sa_applied=$((_sa_applied + 1))
    else
      log_error "stow 失敗: $_sa_pkg"
      printf '%s\n' "$_sa_out"
      return 1
    fi
  done
  if [ "$_sa_applied" -eq 0 ]; then
    log_info "stow: 適用対象のファイルがまだありません (パッケージへ設定を追加してください)"
  fi
  # ~/.ssh を stow が新規作成した場合に緩い権限 (755) になるのを防ぐ
  if [ -d "$HOME/.ssh" ] && [ "$(stat -f '%Lp' "$HOME/.ssh" 2>/dev/null || stat -c '%a' "$HOME/.ssh")" != "700" ]; then
    chmod 700 "$HOME/.ssh"
    # shellcheck disable=SC2088  # メッセージ内の表記のため
    log_info "~/.ssh の権限を 700 にしました"
  fi
}

# stow_remove: 全パッケージのリンクを解除する
stow_remove() {
  _sr_repo="$(dotfiles_repo_dir)"
  if ! cmd_exists stow; then
    log_error "stow がインストールされていません"
    return 1
  fi
  for _sr_pkg in $STOW_PACKAGES; do
    _sr_n="$(stow_pkg_files "$_sr_pkg" | wc -l | tr -d ' ')"
    [ "$_sr_n" -gt 0 ] || continue
    if _sr_out="$(stow --dir="$_sr_repo" --target="$HOME" --delete "$_sr_pkg" 2>&1)"; then
      log_success "unstow: $_sr_pkg"
    else
      log_error "unstow 失敗: $_sr_pkg"
      printf '%s\n' "$_sr_out"
      return 1
    fi
  done
}
